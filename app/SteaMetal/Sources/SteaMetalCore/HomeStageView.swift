import SwiftUI

// MARK: - Home Stage Shell (Locked Adaptive Count Physics, Deep Cast, Hero Bar, Editorial Header & All Games)

/// Home stage hosting all locked elements:
/// - Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel (adaptive 1 / 2..4 linear / 5+ circular)
/// - Element 02 (LOCKED): Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill (collapses `<`/`>` for <= 1)
/// - Element 03 (LOCKED): Open Editorial Top Header (`Left Back` flow) + `Bootstrap Sculpt` Controller Icon Circle
/// - Bottom Bar (LOCKED): Pure centered hairline progress segments ONLY (hidden cleanly when count <= 1)
/// - All Games View (LOCKED): Scrollable & searchable 4-column grid with `Left Back` pill beside Search
public struct HomeStageView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let games: [GameLibraryItem]
    @Binding public var activeGameIndex: Int
    @Binding public var isInfoExpanded: Bool
    @Binding public var isAllGamesOpen: Bool
    @Binding public var isControllersPanelOpen: Bool
    @Binding public var libraryFilter: GameLibraryFilter
    @Binding public var librarySearchQuery: String
    public let isLibrarySyncing: Bool
    public let toastCenter: PopupToastCenter?
    public let connectedDevices: [ConnectedControllerDevice]
    public let testerDevice: ConnectedControllerDevice?
    public let gamepadDiagnostics: LiveGamepadDiagnosticState
    public let hardwareSpec: MacHardwareSpec
    public let telemetrySnapshot: SystemTelemetrySnapshot
    public let frametimesMs: [Double]
    public let frametimeMetrics: FrametimeMetrics
    public let backgroundTasks: [BackgroundTaskUsage]
    public let logStore: SteaMetalLogStore?
    public let updateChecker: AutoUpdateChecker?
    public let playabilitySheetGame: GameLibraryItem?
    public let playabilitySheetReport: PlayabilityReport?
    public let isGpuGuardEnabled: Bool
    public let showControllerNavHint: Bool
    public let controllerPromptStyle: ControllerPromptStyle
    public var onPlayGame: ((GameLibraryItem) -> Void)?
    public var onTuneGame: ((GameLibraryItem) -> Void)?
    public var onBrowseSteam: (() -> Void)?
    public var onSyncLibrary: (() -> Void)?
    public var onOpenBluetoothSettings: (() -> Void)?
    public var onConfigureController: ((ConnectedControllerDevice) -> Void)?
    public var onCloseControllerTester: (() -> Void)?
    public var onResetCircularity: (() -> Void)?
    public var onTestRumble: ((Bool, Bool) -> Void)?
    public var onUpdateDeadzone: ((Int) -> Void)?
    public var onUpdatePromptStyle: ((ControllerPromptStyle) -> Void)?
    public var onToggleVibration: (() -> Void)?
    public var onClosePlayabilitySheet: (() -> Void)?
    public var onCheckUpdatesNow: (() -> Void)?
    public var onToggleAutoUpdate: (() -> Void)?
    public var onToggleGpuGuard: (() -> Void)?
    public var onToggleAppearance: (() -> Void)?
    public var externalTabBinding: Binding<HomeNavTab>?

    @State private var internalActiveTab: HomeNavTab = .library
    @State private var stageBounceOffset: CGFloat = 0
    @State private var stageBounceResetTask: Task<Void, Never>?

    public init(
        games: [GameLibraryItem],
        activeGameIndex: Binding<Int>,
        isInfoExpanded: Binding<Bool> = .constant(false),
        isAllGamesOpen: Binding<Bool> = .constant(false),
        isControllersPanelOpen: Binding<Bool> = .constant(false),
        libraryFilter: Binding<GameLibraryFilter> = .constant(.all),
        librarySearchQuery: Binding<String> = .constant(""),
        isLibrarySyncing: Bool = false,
        toastCenter: PopupToastCenter? = nil,
        activeTab: Binding<HomeNavTab>? = nil,
        connectedDevices: [ConnectedControllerDevice] = [],
        testerDevice: ConnectedControllerDevice? = nil,
        gamepadDiagnostics: LiveGamepadDiagnosticState = .init(),
        hardwareSpec: MacHardwareSpec = .presetM4Base16GB(),
        telemetrySnapshot: SystemTelemetrySnapshot = .zero,
        frametimesMs: [Double] = [],
        frametimeMetrics: FrametimeMetrics = .empty,
        backgroundTasks: [BackgroundTaskUsage] = [],
        logStore: SteaMetalLogStore? = nil,
        updateChecker: AutoUpdateChecker? = nil,
        playabilitySheetGame: GameLibraryItem? = nil,
        playabilitySheetReport: PlayabilityReport? = nil,
        isGpuGuardEnabled: Bool = true,
        showControllerNavHint: Bool = false,
        controllerPromptStyle: ControllerPromptStyle = .xbox,
        onPlayGame: ((GameLibraryItem) -> Void)? = nil,
        onTuneGame: ((GameLibraryItem) -> Void)? = nil,
        onBrowseSteam: (() -> Void)? = nil,
        onSyncLibrary: (() -> Void)? = nil,
        onOpenBluetoothSettings: (() -> Void)? = nil,
        onConfigureController: ((ConnectedControllerDevice) -> Void)? = nil,
        onCloseControllerTester: (() -> Void)? = nil,
        onResetCircularity: (() -> Void)? = nil,
        onTestRumble: ((Bool, Bool) -> Void)? = nil,
        onUpdateDeadzone: ((Int) -> Void)? = nil,
        onUpdatePromptStyle: ((ControllerPromptStyle) -> Void)? = nil,
        onToggleVibration: (() -> Void)? = nil,
        onClosePlayabilitySheet: (() -> Void)? = nil,
        onCheckUpdatesNow: (() -> Void)? = nil,
        onToggleAutoUpdate: (() -> Void)? = nil,
        onToggleGpuGuard: (() -> Void)? = nil,
        onToggleAppearance: (() -> Void)? = nil
    ) {
        self.games = games
        self._activeGameIndex = activeGameIndex
        self._isInfoExpanded = isInfoExpanded
        self._isAllGamesOpen = isAllGamesOpen
        self._isControllersPanelOpen = isControllersPanelOpen
        self._libraryFilter = libraryFilter
        self._librarySearchQuery = librarySearchQuery
        self.isLibrarySyncing = isLibrarySyncing
        self.toastCenter = toastCenter
        self.externalTabBinding = activeTab
        self.connectedDevices = connectedDevices
        self.testerDevice = testerDevice
        self.gamepadDiagnostics = gamepadDiagnostics
        self.hardwareSpec = hardwareSpec
        self.telemetrySnapshot = telemetrySnapshot
        self.frametimesMs = frametimesMs
        self.frametimeMetrics = frametimeMetrics
        self.backgroundTasks = backgroundTasks
        self.logStore = logStore
        self.updateChecker = updateChecker
        self.playabilitySheetGame = playabilitySheetGame
        self.playabilitySheetReport = playabilitySheetReport
        self.isGpuGuardEnabled = isGpuGuardEnabled
        self.showControllerNavHint = showControllerNavHint
        self.controllerPromptStyle = controllerPromptStyle
        self.onPlayGame = onPlayGame
        self.onTuneGame = onTuneGame
        self.onBrowseSteam = onBrowseSteam
        self.onSyncLibrary = onSyncLibrary
        self.onOpenBluetoothSettings = onOpenBluetoothSettings
        self.onConfigureController = onConfigureController
        self.onCloseControllerTester = onCloseControllerTester
        self.onResetCircularity = onResetCircularity
        self.onTestRumble = onTestRumble
        self.onUpdateDeadzone = onUpdateDeadzone
        self.onUpdatePromptStyle = onUpdatePromptStyle
        self.onToggleVibration = onToggleVibration
        self.onClosePlayabilitySheet = onClosePlayabilitySheet
        self.onCheckUpdatesNow = onCheckUpdatesNow
        self.onToggleAutoUpdate = onToggleAutoUpdate
        self.onToggleGpuGuard = onToggleGpuGuard
        self.onToggleAppearance = onToggleAppearance
    }

    private var activeTabBinding: Binding<HomeNavTab> {
        externalTabBinding ?? $internalActiveTab
    }

    private var currentTab: HomeNavTab {
        activeTabBinding.wrappedValue
    }

    private var clampedActiveIndex: Int {
        guard !games.isEmpty else { return 0 }
        return max(0, min(games.count - 1, activeGameIndex))
    }

    private var activeGame: GameLibraryItem? {
        guard games.indices.contains(clampedActiveIndex) else { return nil }
        return games[clampedActiveIndex]
    }

    private var effectiveAllGamesOpen: Bool {
        isAllGamesOpen && !games.isEmpty
    }

    public var body: some View {
        GeometryReader { windowProxy in
            ZStack {
                theme.canvasBackground
                    .ignoresSafeArea()

                VStack(spacing: 0) {
                    // Element 03 (LOCKED): Open Editorial Top Header Bar + Bootstrap Sculpt Controller Circle
                    HomeHeaderView(
                        activeTab: activeTabBinding,
                        isAllGamesOpen: effectiveAllGamesOpen,
                        isControllersPanelOpen: isControllersPanelOpen,
                        gameCount: currentTab == .library ? games.count : 0,
                        onSelectLibraryCarousel: { setAllGamesOpen(false) },
                        onToggleControllers: { toggleControllersPanel() },
                        onOpenAllGames: { setAllGamesOpen(true) }
                    )
                    .frame(maxWidth: 1152)
                    .padding(.horizontal, 44)
                    .padding(.top, 26)

                    // Main Viewport Stage: Library Carousel / All Games / Performance & Logs / System
                    ZStack {
                        switch currentTab {
                        case .library:
                            if !effectiveAllGamesOpen {
                                carouselStage(windowWidth: windowProxy.size.width)
                                    .transition(.opacity)
                            } else {
                                AllGamesLibraryView(
                                    games: games,
                                    activeGameIndex: clampedActiveIndex,
                                    filter: $libraryFilter,
                                    searchQuery: $librarySearchQuery,
                                    onBack: { setAllGamesOpen(false) },
                                    onPickGame: { pickedIndex in
                                        pickGameFromLibrary(pickedIndex)
                                    }
                                )
                                .frame(maxWidth: 1152)
                                .padding(.horizontal, 44)
                                .padding(.top, 20)
                                .transition(.opacity)
                            }

                        case .performance:
                            PerformanceStageView(
                                hardware: hardwareSpec,
                                telemetry: telemetrySnapshot,
                                frametimesMs: frametimesMs,
                                frametimeMetrics: frametimeMetrics,
                                backgroundTasks: backgroundTasks,
                                logStore: logStore ?? SteaMetalLogStore()
                            )
                            .frame(maxWidth: 1152)
                            .padding(.horizontal, 44)
                            .padding(.top, 22)
                            .transition(.opacity)

                        case .system:
                            SystemStageView(
                                hardware: hardwareSpec,
                                updateChecker: updateChecker ?? AutoUpdateChecker(),
                                appearance: theme.appearance,
                                isGpuGuardEnabled: isGpuGuardEnabled,
                                onCheckUpdatesNow: { onCheckUpdatesNow?() },
                                onToggleAutoUpdate: { onToggleAutoUpdate?() },
                                onToggleGpuGuard: { onToggleGpuGuard?() },
                                onToggleAppearance: { onToggleAppearance?() }
                            )
                            .frame(maxWidth: 920)
                            .padding(.horizontal, 44)
                            .padding(.top, 22)
                            .transition(.opacity)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: effectiveAllGamesOpen)
                    .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: currentTab)
                }

                if isControllersPanelOpen {
                    // Dismissible soft scrim behind the floating right Controllers Side Drawer
                    ControllersDrawerSpec.scrimFill(isDark: theme.isDark)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture {
                            setControllersPanelOpen(false)
                        }
                        .transition(.opacity)
                        .zIndex(50)

                    let resolvedDrawerWidth = min(
                        ControllersDrawerSpec.width,
                        max(280, windowProxy.size.width - ControllersDrawerSpec.minHorizontalMargin)
                    )

                    ControllersSideDrawerView(
                        drawerWidth: resolvedDrawerWidth,
                        devices: connectedDevices,
                        onClose: {
                            setControllersPanelOpen(false)
                        },
                        onOpenBluetoothSettings: {
                            if let onOpenBluetoothSettings {
                                onOpenBluetoothSettings()
                            } else {
                                ControllersDrawerSpec.openSystemBluetoothSettings()
                            }
                        },
                        onConfigureDevice: { device in
                            onConfigureController?(device)
                        }
                    )
                    .padding(.top, ControllersDrawerSpec.topInset)
                    .padding(.trailing, ControllersDrawerSpec.trailingInset)
                    .padding(.bottom, ControllersDrawerSpec.bottomInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(Self.drawerTransition)
                    .zIndex(60)
                }

                if let testerDevice {
                    ControllersDrawerSpec.scrimFill(isDark: theme.isDark)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { onCloseControllerTester?() }
                        .transition(.opacity)
                        .zIndex(65)

                    ControllerTesterWindowView(
                        device: testerDevice,
                        diagnostics: gamepadDiagnostics,
                        onClose: { onCloseControllerTester?() },
                        onResetCircularity: { onResetCircularity?() },
                        onTestRumble: { l, r in onTestRumble?(l, r) },
                        onUpdateDeadzone: { dz in onUpdateDeadzone?(dz) },
                        onUpdatePromptStyle: { style in onUpdatePromptStyle?(style) },
                        onToggleVibration: { onToggleVibration?() }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    .zIndex(70)
                }

                if let playabilitySheetGame, let playabilitySheetReport {
                    ControllersDrawerSpec.scrimFill(isDark: theme.isDark)
                        .ignoresSafeArea()
                        .contentShape(Rectangle())
                        .onTapGesture { onClosePlayabilitySheet?() }
                        .transition(.opacity)
                        .zIndex(65)

                    PlayabilityReportSheetView(
                        game: playabilitySheetGame,
                        hardware: hardwareSpec,
                        report: playabilitySheetReport,
                        onClose: { onClosePlayabilitySheet?() },
                        onProceedInstallOrPlay: {
                            onClosePlayabilitySheet?()
                            onPlayGame?(playabilitySheetGame)
                        }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    .zIndex(70)
                }

                if showControllerNavHint {
                    VStack {
                        Spacer()
                        HStack {
                            ControllerNavHintBar(
                                style: controllerPromptStyle,
                                isDrawerOrModalOpen: isControllersPanelOpen || testerDevice != nil || playabilitySheetGame != nil
                            )
                            Spacer()
                        }
                        .padding(.leading, 44)
                        .padding(.bottom, 22)
                    }
                    .allowsHitTesting(false)
                    .transition(.opacity)
                    .zIndex(75)
                }

                if let toastCenter {
                    PopupToastOverlay(center: toastCenter)
                        .zIndex(80)
                }
            }
            .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: isControllersPanelOpen)
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            if press.key == .escape {
                if isControllersPanelOpen {
                    setControllersPanelOpen(false)
                    return .handled
                }
                if effectiveAllGamesOpen {
                    setAllGamesOpen(false)
                    return .handled
                }
                return .ignored
            }

            if press.characters.lowercased() == "c" && press.modifiers.isEmpty && !effectiveAllGamesOpen {
                toggleControllersPanel()
                return .handled
            }

            guard !effectiveAllGamesOpen, !games.isEmpty else { return .ignored }

            if press.key == .leftArrow {
                stepGame(-1)
                return .handled
            }
            if press.key == .rightArrow {
                stepGame(1)
                return .handled
            }
            if press.characters == "/" && press.modifiers.isEmpty {
                setAllGamesOpen(true)
                return .handled
            }
            if press.characters.lowercased() == "i" && press.modifiers.isEmpty {
                withAnimation(SteaMetalTheme.Motion.glide) {
                    isInfoExpanded.toggle()
                }
                return .handled
            }
            return .ignored
        }
    }

    // MARK: - View A: Locked Center Stage Carousel + Symmetric Hero Bar + Adaptive Bottom Hairline

    private func carouselStage(windowWidth: CGFloat) -> some View {
        let stepState = CarouselLayoutEngine.stepButtonState(
            activeIndex: clampedActiveIndex,
            count: games.count
        )

        return VStack(spacing: 0) {
            Spacer(minLength: 8)

            if let game = activeGame {
                VStack(spacing: 0) {
                    // Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
                    CenterStageCarouselView(
                        games: games,
                        activeIndex: $activeGameIndex,
                        referenceWindowWidth: windowWidth,
                        boundaryBounceOffset: stageBounceOffset,
                        onSelectActiveCard: { selected in
                            onPlayGame?(selected)
                        }
                    )
                    .padding(.horizontal, 44)

                    // Element 02 (LOCKED): Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill
                    MinimalSymmetricHeroBarView(
                        game: game,
                        activeIndex: clampedActiveIndex,
                        gameCount: games.count,
                        isInfoExpanded: $isInfoExpanded,
                        onStepPrevious: { stepGame(-1) },
                        onStepNext: { stepGame(1) },
                        onPlay: { onPlayGame?(game) },
                        onTune: { onTuneGame?(game) }
                    )
                    .padding(.top, -8)
                }
            } else {
                // Locked 0-Games Empty Library State: Crosshair + Satin Ribbon + Orbit Ring
                EmptyLibraryView(
                    isSyncing: isLibrarySyncing,
                    onBrowseSteam: { onBrowseSteam?() },
                    onSyncLibrary: { onSyncLibrary?() }
                )
            }

            Spacer(minLength: 10)

            // Locked Bottom Bar: ONLY centered hairline progress segments (hidden cleanly for 0 and 1 games)
            bottomHairlineIndex(visible: stepState.showProgressSegments)
                .padding(.bottom, 26)
        }
    }

    private func bottomHairlineIndex(visible: Bool) -> some View {
        HStack(spacing: 6) {
            if visible {
                ForEach(Array(games.enumerated()), id: \.element.id) { idx, game in
                    let isSelected = idx == clampedActiveIndex
                    Button {
                        if isSnapshot {
                            activeGameIndex = idx
                        } else {
                            withAnimation(SteaMetalTheme.Motion.carouselGlide) {
                                activeGameIndex = idx
                            }
                        }
                    } label: {
                        Capsule()
                            .fill(isSelected ? theme.primaryInk : theme.segmentInactive)
                            .frame(width: isSelected ? 34 : 14, height: 2.5)
                            .padding(.vertical, 6)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(game.title)
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 18, alignment: .center)
        .opacity(visible ? 1 : 0)
        .allowsHitTesting(visible)
        .accessibilityHidden(!visible)
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: clampedActiveIndex)
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: visible)
    }

    // MARK: - Navigation & Bounded Rubber-Band Actions

    private func setAllGamesOpen(_ open: Bool) {
        if open && games.isEmpty { return }
        if isSnapshot {
            isAllGamesOpen = open
        } else {
            withAnimation(SteaMetalTheme.Motion.glide) {
                isAllGamesOpen = open
            }
        }
    }

    private func toggleControllersPanel() {
        setControllersPanelOpen(!isControllersPanelOpen)
    }

    private func setControllersPanelOpen(_ open: Bool) {
        if isSnapshot {
            isControllersPanelOpen = open
        } else {
            withAnimation(SteaMetalTheme.Motion.glide) {
                isControllersPanelOpen = open
            }
        }
    }

    private func pickGameFromLibrary(_ index: Int) {
        guard games.indices.contains(index) else { return }
        if isSnapshot {
            activeGameIndex = index
            isAllGamesOpen = false
        } else {
            withAnimation(SteaMetalTheme.Motion.glide) {
                activeGameIndex = index
                isAllGamesOpen = false
            }
        }
    }

    private func stepGame(_ delta: Int) {
        guard !games.isEmpty else { return }
        let outcome = CarouselLayoutEngine.resolveStep(
            current: clampedActiveIndex,
            delta: delta,
            count: games.count
        )
        if outcome.hitBoundary {
            triggerStageBounce(outcome.bounceOffsetX)
            return
        }
        if outcome.nextIndex != activeGameIndex {
            withAnimation(SteaMetalTheme.Motion.carouselGlide) {
                activeGameIndex = outcome.nextIndex
            }
        }
    }

    private func triggerStageBounce(_ offsetX: CGFloat) {
        guard !isSnapshot else { return }
        stageBounceResetTask?.cancel()
        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
            stageBounceOffset = offsetX
        }
        stageBounceResetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            withAnimation(SteaMetalTheme.Motion.carouselGlide) {
                stageBounceOffset = 0
            }
        }
    }

    private static var drawerTransition: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: DrawerSlideTransitionModifier(offsetX: 28, scale: 0.985, opacity: 0),
                identity: DrawerSlideTransitionModifier(offsetX: 0, scale: 1, opacity: 1)
            ),
            removal: .modifier(
                active: DrawerSlideTransitionModifier(offsetX: 28, scale: 0.985, opacity: 0),
                identity: DrawerSlideTransitionModifier(offsetX: 0, scale: 1, opacity: 1)
            )
        )
    }
}

private struct DrawerSlideTransitionModifier: ViewModifier {
    let offsetX: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .offset(x: offsetX)
            .opacity(opacity)
    }
}
