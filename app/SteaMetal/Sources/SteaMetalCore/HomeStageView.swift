import SwiftUI

// MARK: - Home Stage Shell (Locked Elements 01, 02, 03 + Pure Hairline Bottom Bar + All Games Flow)

/// Home stage hosting all locked elements:
/// - Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
/// - Element 02 (LOCKED): Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill
/// - Element 03 (LOCKED): Open Editorial Top Header (`Left Back` flow) + Single `All Games` pill
/// - Bottom Bar (LOCKED): Pure centered hairline progress segments ONLY (zero side text)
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
    public var onPlayGame: ((GameLibraryItem) -> Void)?
    public var onTuneGame: ((GameLibraryItem) -> Void)?

    @State private var activeTab: HomeNavTab = .library

    public init(
        games: [GameLibraryItem],
        activeGameIndex: Binding<Int>,
        isInfoExpanded: Binding<Bool> = .constant(false),
        isAllGamesOpen: Binding<Bool> = .constant(false),
        isControllersPanelOpen: Binding<Bool> = .constant(false),
        libraryFilter: Binding<GameLibraryFilter> = .constant(.all),
        librarySearchQuery: Binding<String> = .constant(""),
        onPlayGame: ((GameLibraryItem) -> Void)? = nil,
        onTuneGame: ((GameLibraryItem) -> Void)? = nil
    ) {
        self.games = games
        self._activeGameIndex = activeGameIndex
        self._isInfoExpanded = isInfoExpanded
        self._isAllGamesOpen = isAllGamesOpen
        self._isControllersPanelOpen = isControllersPanelOpen
        self._libraryFilter = libraryFilter
        self._librarySearchQuery = librarySearchQuery
        self.onPlayGame = onPlayGame
        self.onTuneGame = onTuneGame
    }

    private var activeGame: GameLibraryItem? {
        guard games.indices.contains(activeGameIndex) else { return games.first }
        return games[activeGameIndex]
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
                        isAllGamesOpen: isAllGamesOpen,
                        isControllersPanelOpen: isControllersPanelOpen,
                        onSelectLibraryCarousel: { setAllGamesOpen(false) },
                        onToggleControllers: { toggleControllersPanel() },
                        onOpenAllGames: { setAllGamesOpen(true) }
                    )
                    .frame(maxWidth: 1152)
                    .padding(.horizontal, 44)
                    .padding(.top, 26)

                    // Main Viewport Stage: Center Carousel <-> Scrollable All Games Grid
                    ZStack {
                        if !isAllGamesOpen {
                            carouselStage(windowWidth: windowProxy.size.width)
                                .transition(.opacity)
                        } else {
                            AllGamesLibraryView(
                                games: games,
                                activeGameIndex: activeGameIndex,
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
                    .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: isAllGamesOpen)
                }
            }
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            if press.key == .escape {
                if isControllersPanelOpen {
                    setControllersPanelOpen(false)
                    return .handled
                }
                if isAllGamesOpen {
                    setAllGamesOpen(false)
                    return .handled
                }
                return .ignored
            }

            if press.characters.lowercased() == "c" && press.modifiers.isEmpty && !isAllGamesOpen {
                toggleControllersPanel()
                return .handled
            }

            guard !isAllGamesOpen else { return .ignored }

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

    // MARK: - View A: Locked Center Stage Carousel + Symmetric Hero Bar + Pure Hairline Bottom Bar

    private func carouselStage(windowWidth: CGFloat) -> some View {
        VStack(spacing: 0) {
            Spacer(minLength: 8)

            VStack(spacing: 0) {
                // Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
                CenterStageCarouselView(
                    games: games,
                    activeIndex: $activeGameIndex,
                    referenceWindowWidth: windowWidth,
                    onSelectActiveCard: { game in
                        onPlayGame?(game)
                    }
                )
                .padding(.horizontal, 44)

                // Element 02 (LOCKED): Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill
                if let game = activeGame {
                    MinimalSymmetricHeroBarView(
                        game: game,
                        isInfoExpanded: $isInfoExpanded,
                        onStepPrevious: { stepGame(-1) },
                        onStepNext: { stepGame(1) },
                        onPlay: { onPlayGame?(game) },
                        onTune: { onTuneGame?(game) }
                    )
                    .padding(.top, -8)
                }
            }

            Spacer(minLength: 10)

            // Locked Bottom Bar Cleanup: ONLY centered hairline progress segments (zero side text)
            bottomHairlineIndex
                .padding(.bottom, 26)
        }
    }

    private var bottomHairlineIndex: some View {
        HStack(spacing: 6) {
            ForEach(Array(games.enumerated()), id: \.element.id) { idx, game in
                let isSelected = idx == activeGameIndex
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
        .frame(maxWidth: .infinity, alignment: .center)
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: activeGameIndex)
    }

    // MARK: - Navigation Actions

    private func setAllGamesOpen(_ open: Bool) {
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
        let next = CarouselLayoutEngine.stepIndex(current: activeGameIndex, delta: delta, count: games.count)
        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
            activeGameIndex = next
        }
    }
}
