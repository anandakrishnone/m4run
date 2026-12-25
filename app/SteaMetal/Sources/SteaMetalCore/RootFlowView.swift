import SwiftUI
import Observation

// MARK: - Application Onboarding & Flow State

public enum AppFlowBeat: Sendable, Equatable {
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

    public let setup: SetupCoordinator
    public let toastCenter: PopupToastCenter
    private let authService: any SteamAuthServicing
    private let bluetoothSettingsHandler: @MainActor () -> Void
    private var watchSetupTask: Task<Void, Never>?
    private var transitionTask: Task<Void, Never>?
    private var librarySyncTask: Task<Void, Never>?

    public init(
        setup: SetupCoordinator? = nil,
        authService: any SteamAuthServicing = PreviewSteamAuthService(),
        games: [GameLibraryItem]? = nil,
        toastCenter: PopupToastCenter? = nil,
        initialBeat: AppFlowBeat = .welcome,
        appearance: SteaMetalAppearance = .dark,
        onOpenBluetoothSettings: (@MainActor () -> Void)? = nil
    ) {
        self.setup = setup ?? SetupCoordinator(
            executor: NativeM4RunExecutor.discoverExecutable().map { NativeM4RunExecutor(executableURL: $0) }
        )
        self.authService = authService
        self.games = games ?? GameLibraryCatalog.defaultGames()
        self.toastCenter = toastCenter ?? PopupToastCenter()
        self.beat = initialBeat
        self.appearance = appearance
        self.bluetoothSettingsHandler = onOpenBluetoothSettings ?? {
            ControllersDrawerSpec.openSystemBluetoothSettings()
        }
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
                    onPlayGame: { game in model.launchGame(game) },
                    onBrowseSteam: { model.browseSteamStore() },
                    onSyncLibrary: { model.triggerLibrarySync() },
                    onOpenBluetoothSettings: { model.openBluetoothSettings() }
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
