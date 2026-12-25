import SwiftUI
import Observation

// MARK: - Application Onboarding & Flow State

public enum AppFlowBeat: Sendable, Equatable {
    case splash
    case welcome
    case signIn
    case earlyProgress
    case connected
    case home
}

@MainActor
@Observable
public final class AppFlowModel {
    public var beat: AppFlowBeat = .welcome
    public var appearance: SteaMetalAppearance = .dark
    public var accountName: String = ""
    public var password: String = ""
    public var isPasswordVisible: Bool = false
    public var authState: SteamAuthState = .idle
    public var shakeProgress: CGFloat = 0
    public var games: [GameLibraryItem]
    public var activeGameIndex: Int = 0
    public var isHeroInfoExpanded: Bool = false
    public var isAllGamesOpen: Bool = false
    public var isControllersPanelOpen: Bool = false
    public var isControllerDrawerOpen: Bool {
        get { isControllersPanelOpen }
        set { isControllersPanelOpen = newValue }
    }
    public var isLibrarySyncing: Bool = false
    public var libraryFilter: GameLibraryFilter = .all
    public var librarySearchQuery: String = ""
    public var activeTab: HomeNavTab = .library
    public var isGpuGuardEnabled: Bool = true
    public var playabilitySheetGame: GameLibraryItem? = nil
    public var playabilitySheetReport: PlayabilityReport? = nil
    public var telemetrySnapshot: SystemTelemetrySnapshot = .zero
    public var frametimesMs: [Double] = []
    public var frametimeMetrics: FrametimeMetrics = .empty
    public var backgroundTasks: [BackgroundTaskUsage] = []

    public let setup: SetupCoordinator
    public let toastCenter: PopupToastCenter
    public let hardwareSpec: MacHardwareSpec
    public let logStore: SteaMetalLogStore
    public let frametimeProfiler: FrametimeRingProfiler
    public let telemetrySampler: AppleSiliconTelemetrySampler
    public let updateChecker: AutoUpdateChecker
    public let controllerHub: ControllerHubModel
    private let authService: any SteamAuthServicing
    private let bluetoothSettingsHandler: @MainActor () -> Void
    private var watchSetupTask: Task<Void, Never>?
    private var transitionTask: Task<Void, Never>?
    private var librarySyncTask: Task<Void, Never>?
    private var telemetryLoopTask: Task<Void, Never>?

    public init(
        setup: SetupCoordinator? = nil,
        authService: any SteamAuthServicing = PreviewSteamAuthService(),
        games: [GameLibraryItem]? = nil,
        toastCenter: PopupToastCenter? = nil,
        initialBeat: AppFlowBeat = .welcome,
        appearance: SteaMetalAppearance = .dark,
        hardwareSpec: MacHardwareSpec? = nil,
        updateChecker: AutoUpdateChecker? = nil,
        controllerHub: ControllerHubModel? = nil,
        onOpenBluetoothSettings: (@MainActor () -> Void)? = nil
    ) {
        // Loop 01: Pure Native Swift executor eliminates the 66.94 ms Rust CLI subprocess hop
        self.setup = setup ?? SetupCoordinator(executor: NativeSwiftSteaMetalExecutor())
        self.authService = authService
        self.games = games ?? GameLibraryCatalog.defaultGames()
        self.toastCenter = toastCenter ?? PopupToastCenter()
        self.beat = initialBeat
        self.appearance = appearance

        let resolvedHardware = hardwareSpec ?? MacHardwareSpec.detectCurrent()
        self.hardwareSpec = resolvedHardware
        let logs = SteaMetalLogStore()
        logs.seedInitialRuntimeEntries(chipName: resolvedHardware.chipName, memoryGB: resolvedHardware.unifiedMemoryGB)
        self.logStore = logs
        self.frametimeProfiler = FrametimeRingProfiler()
        self.telemetrySampler = AppleSiliconTelemetrySampler()
        self.updateChecker = updateChecker ?? AutoUpdateChecker(logStore: logs)
        self.controllerHub = controllerHub ?? ControllerHubModel(logStore: logs)
        self.bluetoothSettingsHandler = onOpenBluetoothSettings ?? {
            ControllersDrawerSpec.openSystemBluetoothSettings()
        }

        self.backgroundTasks = Self.buildBackgroundTasks(
            isSyncing: false,
            updateStatus: self.updateChecker.status,
            controllerCount: self.controllerHub.devices.count,
            telemetry: .zero
        )

        self.controllerHub.onNavCommand = { [weak self] cmd in
            self?.handleControllerCommand(cmd)
        }
        self.controllerHub.onDeviceConnected = { [weak self] device in
            self?.notifyControllerConnected(
                controller: device.kind,
                batteryPercent: device.batteryPercent,
                connection: device.connection
            )
        }
    }

    /// Starts non-blocking background auto-update check, GameController daemon, and live telemetry loop.
    public func startBackgroundServices() {
        controllerHub.startHardwareMonitoring()
        updateChecker.scheduleStartupCheck(delayMs: 900) { [weak self] release in
            guard let self else { return }
            self.notifyProgress(
                task: .update,
                subject: "SteaMetal \(release.version)",
                progress: 1.0
            )
        }
        startTelemetryPolling()
    }

    public func startTelemetryPolling() {
        telemetryLoopTask?.cancel()
        telemetryLoopTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                let sampler = self.telemetrySampler
                let snap = await Task.detached(priority: .utility) {
                    sampler.sample(includeWineProcessScan: true)
                }.value
                self.telemetrySnapshot = snap
                self.frametimesMs = self.frametimeProfiler.recentFrametimesMs(maxPoints: 90)
                self.frametimeMetrics = self.frametimeProfiler.computeMetrics()
                self.backgroundTasks = Self.buildBackgroundTasks(
                    isSyncing: self.isLibrarySyncing,
                    updateStatus: self.updateChecker.status,
                    controllerCount: self.controllerHub.devices.count,
                    telemetry: snap
                )
                try? await Task.sleep(for: .milliseconds(1200))
            }
        }
    }

    public func openPlayabilityReport(for game: GameLibraryItem) {
        let report = PlayabilityEngine.evaluate(game: game, hardware: hardwareSpec)
        logStore.append(
            level: .info,
            category: .playability,
            message: "Checked \(game.title): \(report.verdict.rawValue) (\(report.predictedAvgFPS) FPS, \(report.recommendedBackend))."
        )
        withAnimation(SteaMetalTheme.Motion.glide) {
            playabilitySheetGame = game
            playabilitySheetReport = report
        }
    }

    public func closePlayabilityReport() {
        withAnimation(SteaMetalTheme.Motion.glide) {
            playabilitySheetGame = nil
            playabilitySheetReport = nil
        }
    }

    /// Full Gamepad Navigation Layer: lets the user navigate the entire app strictly with a controller.
    public func handleControllerCommand(_ command: ControllerNavCommand) {
        if beat == .splash || beat == .welcome {
            if command == .confirm {
                beginParallelSignIn()
            }
            return
        }
        guard beat == .home else { return }

        if playabilitySheetGame != nil {
            if command == .back { closePlayabilityReport() }
            else if command == .confirm, let g = playabilitySheetGame {
                closePlayabilityReport()
                launchGame(g)
            }
            return
        }

        if isControllersPanelOpen {
            if command == .back || command == .controllers {
                closeControllersPanel()
            } else if command == .confirm, let dev = controllerHub.activeDevice {
                controllerHub.openConfigureTester(for: dev.id)
            }
            return
        }

        switch command {
        case .previousTab:
            let tabs = HomeNavTab.allCases
            if let idx = tabs.firstIndex(of: activeTab) {
                let prev = (idx - 1 + tabs.count) % tabs.count
                withAnimation(SteaMetalTheme.Motion.glide) { activeTab = tabs[prev] }
            }
        case .nextTab:
            let tabs = HomeNavTab.allCases
            if let idx = tabs.firstIndex(of: activeTab) {
                let next = (idx + 1) % tabs.count
                withAnimation(SteaMetalTheme.Motion.glide) { activeTab = tabs[next] }
            }
        case .moveLeft:
            guard activeTab == .library, !games.isEmpty else { return }
            let step = CarouselLayoutEngine.resolveStep(current: activeGameIndex, delta: -1, count: games.count)
            if !step.hitBoundary {
                withAnimation(SteaMetalTheme.Motion.carouselGlide) { activeGameIndex = step.nextIndex }
            }
        case .moveRight:
            guard activeTab == .library, !games.isEmpty else { return }
            let step = CarouselLayoutEngine.resolveStep(current: activeGameIndex, delta: 1, count: games.count)
            if !step.hitBoundary {
                withAnimation(SteaMetalTheme.Motion.carouselGlide) { activeGameIndex = step.nextIndex }
            }
        case .moveUp, .moveDown:
            if activeTab == .library && !isAllGamesOpen && !games.isEmpty {
                openAllGames()
            }
        case .confirm:
            if activeTab == .library, games.indices.contains(activeGameIndex) {
                let game = games[activeGameIndex]
                if game.installed {
                    launchGame(game)
                } else {
                    openPlayabilityReport(for: game)
                }
            }
        case .back:
            if isAllGamesOpen { closeAllGames() }
            else if activeTab != .library {
                withAnimation(SteaMetalTheme.Motion.glide) { activeTab = .library }
            }
        case .tune:
            if activeTab == .library, games.indices.contains(activeGameIndex) {
                openPlayabilityReport(for: games[activeGameIndex])
            }
        case .controllers:
            toggleControllersPanel()
        case .info:
            toggleHeroInfo()
        }
    }

    private static func buildBackgroundTasks(
        isSyncing: Bool,
        updateStatus: UpdateCheckStatus,
        controllerCount: Int,
        telemetry: SystemTelemetrySnapshot
    ) -> [BackgroundTaskUsage] {
        [
            BackgroundTaskUsage(
                id: "steametal-ui",
                name: "SteaMetal Native Core",
                detail: "Metal UI, telemetry & launcher",
                stateLabel: "Active",
                cpuPercent: max(0.3, min(12.0, telemetry.cpuPercent * 0.08)),
                memoryMB: max(48.0, telemetry.appMemoryMB),
                isActive: true
            ),
            BackgroundTaskUsage(
                id: "controller-daemon",
                name: "GameController Hub",
                detail: controllerCount == 0 ? "Listening for Bluetooth & USB-C" : "\(controllerCount) controller(s) active",
                stateLabel: controllerCount > 0 ? "Connected" : "Idle",
                cpuPercent: controllerCount > 0 ? 0.2 : 0.0,
                memoryMB: 6.4,
                isActive: controllerCount > 0
            ),
            BackgroundTaskUsage(
                id: "auto-updater",
                name: "Background Update Check",
                detail: updateStatus.shortLabel,
                stateLabel: updateStatus == .checking ? "Checking" : "Standby",
                cpuPercent: updateStatus == .checking ? 0.4 : 0.0,
                memoryMB: 2.1,
                isActive: updateStatus == .checking
            ),
            BackgroundTaskUsage(
                id: "library-sync",
                name: "Steam Library & Shader Cache",
                detail: isSyncing ? "Syncing Steam manifests" : "DXMT cache ready",
                stateLabel: isSyncing ? "Syncing" : "Ready",
                cpuPercent: isSyncing ? 1.8 : 0.0,
                memoryMB: max(12.0, telemetry.wineMemoryMB),
                isActive: isSyncing || telemetry.wineProcessCount > 0
            )
        ]
    }

    public var theme: SteaMetalTheme {
        SteaMetalTheme(appearance: appearance)
    }

    public func toggleAppearance() {
        withAnimation(SteaMetalTheme.Motion.expand) {
            appearance = (appearance == .dark) ? .light : .dark
        }
    }

    public func replayFromWelcome() {
        watchSetupTask?.cancel()
        transitionTask?.cancel()
        setup.reset()
        authState = .idle
        shakeProgress = 0
        withAnimation(SteaMetalTheme.Motion.glide) {
            beat = .welcome
        }
    }

    public func openHome() {
        watchSetupTask?.cancel()
        transitionTask?.cancel()
        withAnimation(SteaMetalTheme.Motion.glide) {
            beat = .home
        }
    }

    public func toggleHeroInfo() {
        guard !games.isEmpty else { return }
        withAnimation(SteaMetalTheme.Motion.glide) {
            isHeroInfoExpanded.toggle()
        }
    }

    public func setHeroInfoExpanded(_ expanded: Bool) {
        withAnimation(SteaMetalTheme.Motion.glide) {
            isHeroInfoExpanded = games.isEmpty ? false : expanded
        }
    }

    public func openAllGames() {
        guard !games.isEmpty else { return }
        withAnimation(SteaMetalTheme.Motion.glide) {
            isAllGamesOpen = true
        }
    }

    public func closeAllGames() {
        withAnimation(SteaMetalTheme.Motion.glide) {
            isAllGamesOpen = false
        }
    }

    public func toggleControllersPanel() {
        withAnimation(SteaMetalTheme.Motion.glide) {
            isControllersPanelOpen.toggle()
        }
    }

    public func closeControllersPanel() {
        withAnimation(SteaMetalTheme.Motion.glide) {
            isControllersPanelOpen = false
        }
    }

    public func openBluetoothSettings() {
        bluetoothSettingsHandler()
    }

    public func browseSteamStore() {
        toastCenter.enqueue(
            kind: .store,
            title: "Opening Steam Store",
            subtitle: "store.steampowered.com"
        )
    }

    public func notifyControllerConnected(
        controller: HardwareControllerKind,
        batteryPercent: Int? = nil,
        connection: ControllerConnectionType,
        separator: ControllerMetaSeparator = .besideTitle
    ) {
        toastCenter.enqueueController(
            controller: controller,
            batteryPercent: batteryPercent,
            connection: connection,
            separator: separator,
            actionLabel: "Setup"
        ) { [weak self] in
            self?.isControllersPanelOpen = true
        }
    }

    @discardableResult
    public func notifyControllerBatteryLow(
        controller: HardwareControllerKind,
        batteryPercent: Int
    ) -> PopupToastItem {
        toastCenter.presentBatteryLowToast(
            controller: controller,
            batteryPercent: batteryPercent
        )
    }

    @discardableResult
    public func notifySteamOffline(
        reason: OfflineToastReason = .connection,
        onRetry: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let retryHandler: @MainActor () -> Void
        if let onRetry {
            retryHandler = onRetry
        } else {
            retryHandler = { [weak self] in
                self?.triggerLibrarySync()
            }
        }
        return toastCenter.presentOfflineToast(
            reason: reason,
            onRetry: retryHandler
        )
    }

    @discardableResult
    public func notifyLaunchFailed(
        game: GameLibraryItem,
        reason: LaunchFailureReason = .couldNotLaunch,
        onRetry: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let retryHandler: @MainActor () -> Void
        if let onRetry {
            retryHandler = onRetry
        } else {
            retryHandler = { [weak self] in
                self?.launchGame(game)
            }
        }
        return toastCenter.presentLaunchFailedToast(
            gameTitle: game.title,
            gameID: Int(game.id) ?? 0,
            reason: reason,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL,
            onRetry: retryHandler
        )
    }

    @discardableResult
    public func notifyLaunchFailed(
        gameTitle: String,
        gameID: Int,
        reason: LaunchFailureReason = .couldNotLaunch,
        gameCover: GameCoverSpec? = nil,
        onRetry: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        toastCenter.presentLaunchFailedToast(
            gameTitle: gameTitle,
            gameID: gameID,
            reason: reason,
            gameCover: gameCover,
            onRetry: onRetry
        )
    }

    @discardableResult
    public func notifySessionExpired(
        reason: SessionExpiredReason = .expired,
        onSignIn: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let signInHandler: @MainActor () -> Void
        if let onSignIn {
            signInHandler = onSignIn
        } else {
            signInHandler = { [weak self] in
                self?.beginParallelSignIn()
            }
        }
        return toastCenter.presentSessionExpiredToast(
            reason: reason,
            onSignIn: signInHandler
        )
    }

    @discardableResult
    public func notifyProgress(
        id: UUID = UUID(),
        task: ProgressToastTask,
        subject: String,
        progress: Double,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil,
        onAction: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let metadata = ProgressToastMetadata(
            task: task,
            subject: subject,
            progress: progress,
            gameCover: gameCover,
            localArtworkURL: localArtworkURL
        )
        return toastCenter.upsertProgressToast(
            id: id,
            metadata: metadata,
            onAction: onAction
        )
    }

    @discardableResult
    public func notifyProgress(
        id: UUID = UUID(),
        task: ProgressToastTask,
        game: GameLibraryItem,
        progress: Double,
        onAction: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let resolvedAction: (@MainActor () -> Void)?
        if let onAction {
            resolvedAction = onAction
        } else if task == .update {
            resolvedAction = nil
        } else {
            resolvedAction = { [weak self] in
                self?.launchGame(game)
            }
        }
        return notifyProgress(
            id: id,
            task: task,
            subject: game.title,
            progress: progress,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL,
            onAction: resolvedAction
        )
    }

    @discardableResult
    public func notifyGameLaunching(
        id: UUID = UUID(),
        game: GameLibraryItem,
        phase: LaunchPhase = .starting,
        onStop: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let metadata = LaunchToastMetadata(game: game, phase: phase)
        return toastCenter.upsertLaunchToast(
            id: id,
            metadata: metadata,
            onStop: onStop
        )
    }

    @discardableResult
    public func notifyGameLaunching(
        id: UUID = UUID(),
        gameTitle: String,
        gameID: Int,
        phase: LaunchPhase = .starting,
        gameCover: GameCoverSpec? = nil,
        onStop: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let metadata = LaunchToastMetadata(
            gameTitle: gameTitle,
            gameID: gameID,
            phase: phase,
            gameCover: gameCover
        )
        return toastCenter.upsertLaunchToast(
            id: id,
            metadata: metadata,
            onStop: onStop
        )
    }

    public func launchGame(_ game: GameLibraryItem) {
        if game.installed {
            notifyGameLaunching(game: game, phase: .starting)
        } else {
            notifyProgress(task: .install, game: game, progress: 0.0)
        }
    }

    @discardableResult
    public func notifyLibrarySynced(event: SyncToastEvent) -> PopupToastItem {
        toastCenter.enqueueSync(event: event)
    }

    @discardableResult
    public func notifyLibrarySynced(gameCount: Int? = nil) -> PopupToastItem {
        notifyLibrarySynced(event: .library(gameCount: gameCount ?? games.count))
    }

    public func triggerLibrarySync(durationMs: Int = 880) {
        librarySyncTask?.cancel()
        isLibrarySyncing = true
        librarySyncTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(durationMs))
            guard let self, !Task.isCancelled else { return }
            self.isLibrarySyncing = false
            self.notifyLibrarySynced(event: .library(gameCount: self.games.count))
        }
    }

    public func cancelLibrarySync() {
        librarySyncTask?.cancel()
        librarySyncTask = nil
        isLibrarySyncing = false
    }

    public func pickGameFromAllGames(at index: Int) {
        guard games.indices.contains(index) else { return }
        withAnimation(SteaMetalTheme.Motion.glide) {
            activeGameIndex = index
            isAllGamesOpen = false
        }
    }

    public func beginParallelSignIn(runNativeProcess: Bool = false) {
        watchSetupTask?.cancel()
        transitionTask?.cancel()
        authState = .idle
        shakeProgress = 0
        setup.startParallelSetup(runNativeProcess: runNativeProcess)
        withAnimation(SteaMetalTheme.Motion.glide) {
            beat = .signIn
        }
    }

    public func clearCredentialsError() {
        if case .invalidCredentials = authState {
            authState = .idle
        }
    }

    public func togglePasswordVisibility() {
        withAnimation(SteaMetalTheme.Motion.eyeMorph) {
            isPasswordVisible.toggle()
        }
    }

    public func triggerInvalidCredentials(message: String = "Incorrect account name or password.") {
        authState = .invalidCredentials(message: message)
        shakeProgress = 0
        withAnimation(.linear(duration: SpringShakeMath.defaultDuration)) {
            shakeProgress = 1.0
        }
    }

    public func submitCredentials() {
        clearCredentialsError()
        let user = accountName
        let pass = password
        authState = .authenticating

        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let result = try await self.authService.signInWithCredentials(
                    accountName: user,
                    password: pass
                )
                self.completeAuthentication(accountName: result.accountName)
            } catch {
                self.triggerInvalidCredentials()
            }
        }
    }

    public func approveQRScan() {
        clearCredentialsError()
        completeAuthentication(accountName: accountName.isEmpty ? "Steam Player" : accountName)
    }

    private func completeAuthentication(accountName: String) {
        authState = .authenticated(accountName: accountName)
        if !setup.isComplete {
            withAnimation(SteaMetalTheme.Motion.glide) {
                beat = .earlyProgress
            }
            watchEarlyProgressCompletion()
        } else {
            withAnimation(SteaMetalTheme.Motion.glide) {
                beat = .connected
            }
            transitionTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(780))
                guard let self, !Task.isCancelled else { return }
                withAnimation(SteaMetalTheme.Motion.glide) {
                    self.beat = .home
                }
            }
        }
    }

    private func watchEarlyProgressCompletion() {
        watchSetupTask?.cancel()
        watchSetupTask = Task { @MainActor [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                if self.setup.isComplete {
                    try? await Task.sleep(for: .milliseconds(580))
                    guard !Task.isCancelled else { return }
                    withAnimation(SteaMetalTheme.Motion.glide) {
                        self.beat = .home
                    }
                    return
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
        }
    }
}

// MARK: - Root Flow View

public struct RootFlowView: View {
    @Bindable public var model: AppFlowModel

    public init(model: AppFlowModel) {
        self.model = model
    }

    public var body: some View {
        ZStack {
            model.theme.canvasBackground
                .ignoresSafeArea()

            switch model.beat {
            case .splash:
                SplashScreenView {
                    withAnimation(SteaMetalTheme.Motion.glide) {
                        model.beat = .welcome
                    }
                }
                .transition(.opacity)

            case .welcome:
                WelcomeView {
                    model.beginParallelSignIn()
                }
                .transition(.opacity)

            case .signIn:
                SignInView(
                    accountName: Binding(
                        get: { model.accountName },
                        set: {
                            model.accountName = $0
                            model.clearCredentialsError()
                        }
                    ),
                    password: Binding(
                        get: { model.password },
                        set: {
                            model.password = $0
                            model.clearCredentialsError()
                        }
                    ),
                    isPasswordVisible: model.isPasswordVisible,
                    errorMessage: model.authState.errorMessage,
                    shakeProgress: model.shakeProgress,
                    setupSample: model.setup.sample,
                    railPhase: model.setup.railPhase,
                    thugalgalParticles: model.setup.thugalgalParticles,
                    dissolveStartTime: model.setup.dissolveStartTime,
                    onTogglePasswordVisibility: {
                        model.togglePasswordVisibility()
                    },
                    onQRScan: {
                        model.approveQRScan()
                    },
                    onSubmit: {
                        model.submitCredentials()
                    },
                    onBackToWelcome: {
                        model.replayFromWelcome()
                    }
                )
                .transition(.opacity)

            case .earlyProgress:
                EarlyProgressView(sample: model.setup.sample)
                    .transition(.opacity)

            case .connected:
                ConnectedBeatView()
                    .transition(.opacity)

            case .home:
                HomeStageView(
                    games: model.games,
                    activeGameIndex: $model.activeGameIndex,
                    isInfoExpanded: $model.isHeroInfoExpanded,
                    isAllGamesOpen: $model.isAllGamesOpen,
                    isControllersPanelOpen: $model.isControllersPanelOpen,
                    libraryFilter: $model.libraryFilter,
                    librarySearchQuery: $model.librarySearchQuery,
                    isLibrarySyncing: model.isLibrarySyncing,
                    toastCenter: model.toastCenter,
                    activeTab: $model.activeTab,
                    connectedDevices: model.controllerHub.devices,
                    testerDevice: model.controllerHub.isTesterWindowOpen ? model.controllerHub.activeDevice : nil,
                    gamepadDiagnostics: model.controllerHub.diagnostics,
                    hardwareSpec: model.hardwareSpec,
                    telemetrySnapshot: model.telemetrySnapshot,
                    frametimesMs: model.frametimesMs,
                    frametimeMetrics: model.frametimeMetrics,
                    backgroundTasks: model.backgroundTasks,
                    logStore: model.logStore,
                    updateChecker: model.updateChecker,
                    playabilitySheetGame: model.playabilitySheetGame,
                    playabilitySheetReport: model.playabilitySheetReport,
                    isGpuGuardEnabled: model.isGpuGuardEnabled,
                    showControllerNavHint: model.controllerHub.isControllerNavigating || !model.controllerHub.devices.isEmpty,
                    controllerPromptStyle: model.controllerHub.activePromptStyle,
                    onPlayGame: { game in model.launchGame(game) },
                    onTuneGame: { game in model.openPlayabilityReport(for: game) },
                    onBrowseSteam: { model.browseSteamStore() },
                    onSyncLibrary: { model.triggerLibrarySync() },
                    onOpenBluetoothSettings: { model.openBluetoothSettings() },
                    onConfigureController: { dev in model.controllerHub.openConfigureTester(for: dev.id) },
                    onCloseControllerTester: { model.controllerHub.closeConfigureTester() },
                    onResetCircularity: { model.controllerHub.resetCircularityTraces() },
                    onTestRumble: { l, r in model.controllerHub.testRumble(leftMotor: l, rightMotor: r) },
                    onUpdateDeadzone: { dz in
                        if let id = model.controllerHub.activeDevice?.id {
                            model.controllerHub.updateDeadzone(for: id, percent: dz)
                        }
                    },
                    onUpdatePromptStyle: { style in
                        if let id = model.controllerHub.activeDevice?.id {
                            model.controllerHub.updatePromptStyle(for: id, style: style)
                        }
                    },
                    onToggleVibration: {
                        if let id = model.controllerHub.activeDevice?.id {
                            model.controllerHub.toggleVibration(for: id)
                        }
                    },
                    onClosePlayabilitySheet: { model.closePlayabilityReport() },
                    onCheckUpdatesNow: {
                        Task { _ = await model.updateChecker.checkNow(silentIfOffline: false) }
                    },
                    onToggleAutoUpdate: { model.updateChecker.isAutoCheckEnabled.toggle() },
                    onToggleGpuGuard: { model.isGpuGuardEnabled.toggle() },
                    onToggleAppearance: { model.toggleAppearance() }
                )
                .transition(.opacity)
            }
        }
        .environment(\.steametalTheme, model.theme)
        .preferredColorScheme(model.appearance == .dark ? .dark : .light)
    }
}

/// Serene flat Connected confirmation micro-beat shown when setup already finished before sign-in.
public struct ConnectedBeatView: View {
    @Environment(\.steametalTheme) private var theme
    @State private var tickProgress: CGFloat = 0

    public init() {}

    public var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()
            ZStack {
                Circle()
                    .stroke(theme.primaryInk.opacity(0.18), lineWidth: 1.5)
                    .frame(width: 41, height: 41)
                ConnectedCheckShape()
                    .trim(from: 0, to: tickProgress)
                    .stroke(
                        theme.primaryInk,
                        style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text("Connected.")
                    .font(.system(size: 52, weight: .semibold))
                    .tracking(-2.34)
                    .foregroundStyle(theme.primaryInk)
                Text("Opening your library")
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(theme.mutedInk)
            }
            Spacer()
        }
        .frame(maxWidth: 1024, alignment: .leading)
        .padding(.horizontal, 56)
        .onAppear {
            withAnimation(SteaMetalTheme.Motion.glide.delay(0.12)) {
                tickProgress = 1.0
            }
        }
    }
}

private struct ConnectedCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 44.0
        let sy = rect.height / 44.0
        var path = Path()
        path.move(to: CGPoint(x: 13.5 * sx, y: 22.5 * sy))
        path.addLine(to: CGPoint(x: 19.5 * sx, y: 28.5 * sy))
        path.addLine(to: CGPoint(x: 31.0 * sx, y: 16.5 * sy))
        return path
    }
}
