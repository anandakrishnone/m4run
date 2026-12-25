import SwiftUI

// MARK: - Home Stage Shell (Locked Elements 01 & 02 + Modular Provisional Chrome)

public enum HomeNavTab: String, CaseIterable, Sendable, Identifiable {
    case library = "Library"
    case performance = "Performance"
    case system = "System"

    public var id: String { rawValue }
}

/// Home shell hosting:
/// - Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
/// - Element 02 (LOCKED): Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill
/// Remaining Home chrome (top bar, bottom bar) stays cleanly modular for element-by-element locking.
public struct HomeStageView: View {
    @Environment(\.steametalTheme) private var theme

    public let games: [GameLibraryItem]
    @Binding public var activeGameIndex: Int
    @Binding public var isInfoExpanded: Bool
    public let hardwareWhisper: String
    public var onPlayGame: ((GameLibraryItem) -> Void)?
    public var onTuneGame: ((GameLibraryItem) -> Void)?
    public var onOpenAllGames: (() -> Void)?

    @State private var activeTab: HomeNavTab = .library
    @State private var brandAssemblyOffset: CGFloat = 0
    @Namespace private var navNamespace
    @Namespace private var viewModeNamespace

    public init(
        games: [GameLibraryItem],
        activeGameIndex: Binding<Int>,
        isInfoExpanded: Binding<Bool> = .constant(false),
        hardwareWhisper: String = "Apple M4 · Xbox Wireless",
        onPlayGame: ((GameLibraryItem) -> Void)? = nil,
        onTuneGame: ((GameLibraryItem) -> Void)? = nil,
        onOpenAllGames: (() -> Void)? = nil
    ) {
        self.games = games
        self._activeGameIndex = activeGameIndex
        self._isInfoExpanded = isInfoExpanded
        self.hardwareWhisper = hardwareWhisper
        self.onPlayGame = onPlayGame
        self.onTuneGame = onTuneGame
        self.onOpenAllGames = onOpenAllGames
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
                    // Element Slot 3 (Provisional until individually locked): Persistent App Top Bar
                    topBar
                        .frame(maxWidth: 1152)
                        .padding(.horizontal, 44)
                        .padding(.top, 26)

                    Spacer(minLength: 8)

                    VStack(spacing: 0) {
                        // Element 01 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
                        CenterStageCarouselView(
                            games: games,
                            activeIndex: $activeGameIndex,
                            referenceWindowWidth: windowProxy.size.width,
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

                    // Element Slot 4 (Provisional until individually locked): Quiet Bottom Bar + Hairline Index
                    bottomBar
                        .frame(maxWidth: 1152)
                        .padding(.horizontal, 44)
                        .padding(.bottom, 26)
                }
            }
        }
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(phases: .down) { press in
            if press.key == .leftArrow {
                stepGame(-1)
                return .handled
            }
            if press.key == .rightArrow {
                stepGame(1)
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

    // MARK: - Top Bar (Modular Slot)

    private var topBar: some View {
        ZStack {
            HStack(spacing: 16) {
                Button(action: triggerBrandAssembly) {
                    HStack(spacing: 12) {
                        BrandIconView(size: 36, assemblyOffset: brandAssemblyOffset)
                        Text("SteaMetal")
                            .font(.system(size: 15, weight: .semibold))
                            .tracking(-0.30)
                            .foregroundStyle(theme.primaryInk)
                    }
                }
                .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.97))

                Spacer()

                HStack(spacing: 2) {
                    viewModeButton(title: "Carousel", icon: .carousel, isSelected: true) {}
                    viewModeButton(title: "All Games", icon: .gridSearch, isSelected: false) {
                        onOpenAllGames?()
                    }
                }
                .padding(4)
                .background(
                    Capsule()
                        .fill(theme.pillSurfaceFill)
                        .overlay(Capsule().strokeBorder(theme.pillSurfaceBorder, lineWidth: 1))
                )
            }

            HStack(spacing: 2) {
                ForEach(HomeNavTab.allCases) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        withAnimation(SteaMetalTheme.Motion.glide) {
                            activeTab = tab
                        }
                    } label: {
                        Text(tab.rawValue)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(theme.primaryInk.opacity(isSelected ? 1.0 : 0.58))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 7)
                            .background {
                                if isSelected {
                                    Capsule()
                                        .fill(theme.navThumbFill)
                                        .matchedGeometryEffect(id: "homeNavThumb", in: navNamespace)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(theme.pillSurfaceFill)
                    .overlay(Capsule().strokeBorder(theme.pillSurfaceBorder, lineWidth: 1))
            )
        }
    }

    private enum ViewSwitchIcon {
        case carousel
        case gridSearch
    }

    private func viewModeButton(
        title: String,
        icon: ViewSwitchIcon,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Group {
                    switch icon {
                    case .carousel:
                        CarouselPillGlyph()
                    case .gridSearch:
                        AllGamesPillGlyph()
                    }
                }
                .frame(width: 13, height: 13)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(theme.primaryInk.opacity(isSelected ? 1.0 : 0.60))
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background {
                if isSelected {
                    Capsule()
                        .fill(theme.navThumbFill)
                        .matchedGeometryEffect(id: "homeViewSwitchThumb", in: viewModeNamespace)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Bottom Bar + Hairline Index (Modular Slot)

    private var bottomBar: some View {
        ZStack {
            HStack(spacing: 16) {
                Text(hardwareWhisper)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.mutedInk)

                Spacer()

                Button {
                    onOpenAllGames?()
                } label: {
                    Text("\(activeGameIndex + 1) / \(max(1, games.count)) · Search /")
                        .font(.system(size: 12, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(theme.mutedInk)
                }
                .buttonStyle(.plain)
            }

            HStack(spacing: 6) {
                ForEach(Array(games.enumerated()), id: \.element.id) { idx, game in
                    let isSelected = idx == activeGameIndex
                    Button {
                        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
                            activeGameIndex = idx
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
            .animation(SteaMetalTheme.Motion.glide, value: activeGameIndex)
        }
    }

    private func stepGame(_ delta: Int) {
        guard !games.isEmpty else { return }
        let next = CarouselLayoutEngine.stepIndex(current: activeGameIndex, delta: delta, count: games.count)
        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
            activeGameIndex = next
        }
    }

    private func triggerBrandAssembly() {
        withAnimation(SteaMetalTheme.Motion.tactile) {
            brandAssemblyOffset = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(SteaMetalTheme.Motion.assembly) {
                brandAssemblyOffset = 0.0
            }
        }
    }
}

// MARK: - Top Bar Pill Glyphs

private struct CarouselPillGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let strokeW = 1.8 * min(sx, sy)

            context.stroke(
                Path(roundedRect: CGRect(x: 7.5 * sx, y: 5.5 * sy, width: 9 * sx, height: 13 * sy), cornerRadius: 2.2 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.opacity = 0.5
            context.stroke(
                Path(roundedRect: CGRect(x: 2.2 * sx, y: 8 * sy, width: 3.5 * sx, height: 8 * sy), cornerRadius: 1.2 * sx),
                with: .foreground,
                lineWidth: 1.5 * min(sx, sy)
            )
            context.stroke(
                Path(roundedRect: CGRect(x: 18.3 * sx, y: 8 * sy, width: 3.5 * sx, height: 8 * sy), cornerRadius: 1.2 * sx),
                with: .foreground,
                lineWidth: 1.5 * min(sx, sy)
            )
        }
    }
}

private struct AllGamesPillGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let strokeW = 1.7 * min(sx, sy)

            context.stroke(
                Path(roundedRect: CGRect(x: 3 * sx, y: 3 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(roundedRect: CGRect(x: 13.8 * sx, y: 3 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(roundedRect: CGRect(x: 3 * sx, y: 13.8 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: 14 * sx, y: 14 * sy, width: 6.4 * sx, height: 6.4 * sy)),
                with: .foreground,
                lineWidth: strokeW
            )
            var handle = Path()
            handle.move(to: CGPoint(x: 19.8 * sx, y: 19.8 * sy))
            handle.addLine(to: CGPoint(x: 21.5 * sx, y: 21.5 * sy))
            context.stroke(handle, with: .foreground, style: StrokeStyle(lineWidth: strokeW, lineCap: .round))
        }
    }
}
