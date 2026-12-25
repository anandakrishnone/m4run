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
    public var onPlayGame: ((GameLibraryItem) -> Void)?
    public var onTuneGame: ((GameLibraryItem) -> Void)?
    public var onBrowseSteam: (() -> Void)?
    public var onSyncLibrary: (() -> Void)?
    public var onOpenBluetoothSettings: (() -> Void)?

    @State private var activeTab: HomeNavTab = .library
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
        onPlayGame: ((GameLibraryItem) -> Void)? = nil,
        onTuneGame: ((GameLibraryItem) -> Void)? = nil,
        onBrowseSteam: (() -> Void)? = nil,
        onSyncLibrary: (() -> Void)? = nil,
        onOpenBluetoothSettings: (() -> Void)? = nil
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
        self.onPlayGame = onPlayGame
        self.onTuneGame = onTuneGame
        self.onBrowseSteam = onBrowseSteam
        self.onSyncLibrary = onSyncLibrary
        self.onOpenBluetoothSettings = onOpenBluetoothSettings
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
                        activeTab: $activeTab,
                        isAllGamesOpen: effectiveAllGamesOpen,
                        isControllersPanelOpen: isControllersPanelOpen,
                        gameCount: games.count,
                        onSelectLibraryCarousel: { setAllGamesOpen(false) },
                        onToggleControllers: { toggleControllersPanel() },
                        onOpenAllGames: { setAllGamesOpen(true) }
                    )
                    .frame(maxWidth: 1152)
                    .padding(.horizontal, 44)
                    .padding(.top, 26)

                    // Main Viewport Stage: Center Carousel <-> Scrollable All Games Grid
                    ZStack {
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
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: effectiveAllGamesOpen)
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
                        onClose: {
                            setControllersPanelOpen(false)
                        },
                        onOpenBluetoothSettings: {
                            if let onOpenBluetoothSettings {
                                onOpenBluetoothSettings()
                            } else {
                                ControllersDrawerSpec.openSystemBluetoothSettings()
                            }
                        }
                    )
                    .padding(.top, ControllersDrawerSpec.topInset)
                    .padding(.trailing, ControllersDrawerSpec.trailingInset)
                    .padding(.bottom, ControllersDrawerSpec.bottomInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .transition(Self.drawerTransition)
                    .zIndex(60)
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
