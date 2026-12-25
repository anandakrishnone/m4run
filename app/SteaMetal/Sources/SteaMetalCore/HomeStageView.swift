import SwiftUI

// MARK: - Home Stage Shell (Hosting Locked Center Stage + Soft Focus + Deep Cast Carousel)

public enum HomeNavTab: String, CaseIterable, Sendable, Identifiable {
    case library = "Library"
    case performance = "Performance"
    case system = "System"

    public var id: String { rawValue }
}

/// Home shell hosting the locked Center Stage + Soft Focus + Deep Cast Carousel.
/// Surrounding Home chrome (top bar, active caption/controls, bottom bar) is kept
/// cleanly modular so each remaining element can be locked and refined individually.
public struct HomeStageView: View {
    @Environment(\.steametalTheme) private var theme

    public let games: [GameLibraryItem]
    @Binding public var activeGameIndex: Int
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
        hardwareWhisper: String = "Apple M4 · Xbox Wireless",
        onPlayGame: ((GameLibraryItem) -> Void)? = nil,
        onTuneGame: ((GameLibraryItem) -> Void)? = nil,
        onOpenAllGames: (() -> Void)? = nil
    ) {
        self.games = games
        self._activeGameIndex = activeGameIndex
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
                    // Element Slot 2 (Provisional until individually locked): Persistent App Top Bar
                    topBar
                        .frame(maxWidth: 1152)
                        .padding(.horizontal, 44)
                        .padding(.top, 26)

                    Spacer(minLength: 8)

                    // Element Slot 1 (LOCKED): Center Stage + Soft Focus + Deep Cast Carousel
                    VStack(spacing: 0) {
                        CenterStageCarouselView(
                            games: games,
                            activeIndex: $activeGameIndex,
                            referenceWindowWidth: windowProxy.size.width,
                            onSelectActiveCard: { game in
                                onPlayGame?(game)
                            }
                        )
                        .padding(.horizontal, 44)

                        // Element Slot 3 (Provisional until individually locked): Active Game Copy + Actions
                        if let game = activeGame {
                            activeGameCaption(game)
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

    // MARK: - Active Game Caption + Controls (Modular Slot)

    private func activeGameCaption(_ game: GameLibraryItem) -> some View {
        VStack(spacing: 10) {
            Text(game.title)
                .font(.system(size: 40, weight: .semibold))
                .tracking(-1.60)
                .foregroundStyle(theme.primaryInk)
                .lineLimit(1)

            Text(game.carouselMetaLine)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(theme.mutedInk)
                .lineLimit(1)

            HStack(spacing: 10) {
                stepCircleButton(direction: -1, accessibilityLabel: "Previous game")

                Button {
                    onPlayGame?(game)
                } label: {
                    HStack(spacing: 10) {
                        PlayTriangleShape()
                            .fill(theme.ctaForeground)
                            .frame(width: 11, height: 12)
                        Text(game.primaryActionLabel)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(theme.ctaForeground)
                    }
                    .padding(.horizontal, 32)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(theme.ctaBackground))
                }
                .buttonStyle(FlatTactileButtonStyle())

                Button {
                    onTuneGame?(game)
                } label: {
                    HStack(spacing: 8) {
                        SlidersGlyph()
                            .frame(width: 15, height: 15)
                        Text("Tune")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(theme.primaryInk)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)
                    .background(Capsule().fill(theme.softActionFill))
                }
                .buttonStyle(FlatTactileButtonStyle())

                stepCircleButton(direction: 1, accessibilityLabel: "Next game")
            }
            .padding(.top, 8)
        }
        .id(game.id)
        .transition(.opacity)
    }

    private func stepCircleButton(direction: Int, accessibilityLabel: String) -> some View {
        Button {
            stepGame(direction)
        } label: {
            ChevronGlyph(pointsRight: direction > 0)
                .stroke(
                    theme.primaryInk,
                    style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 15, height: 15)
                .frame(width: 38, height: 38)
                .background(Circle().fill(theme.softActionFill))
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.92))
        .accessibilityLabel(accessibilityLabel)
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

// MARK: - Crisp Native Vector Glyphs

private struct PlayTriangleShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct ChevronGlyph: Shape {
    let pointsRight: Bool

    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        if pointsRight {
            path.move(to: CGPoint(x: 9.5 * sx, y: 6.0 * sy))
            path.addLine(to: CGPoint(x: 15.5 * sx, y: 12.0 * sy))
            path.addLine(to: CGPoint(x: 9.5 * sx, y: 18.0 * sy))
        } else {
            path.move(to: CGPoint(x: 14.5 * sx, y: 6.0 * sy))
            path.addLine(to: CGPoint(x: 8.5 * sx, y: 12.0 * sy))
            path.addLine(to: CGPoint(x: 14.5 * sx, y: 18.0 * sy))
        }
        return path
    }
}

private struct SlidersGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            var lines = Path()
            lines.move(to: CGPoint(x: 4 * sx, y: 7 * sy))
            lines.addLine(to: CGPoint(x: 14 * sx, y: 7 * sy))
            lines.move(to: CGPoint(x: 18 * sx, y: 7 * sy))
            lines.addLine(to: CGPoint(x: 20 * sx, y: 7 * sy))
            lines.move(to: CGPoint(x: 4 * sx, y: 17 * sy))
            lines.addLine(to: CGPoint(x: 8 * sx, y: 17 * sy))
            lines.move(to: CGPoint(x: 12 * sx, y: 17 * sy))
            lines.addLine(to: CGPoint(x: 20 * sx, y: 17 * sy))

            let style = StrokeStyle(lineWidth: 1.8 * min(sx, sy), lineCap: .round)
            context.stroke(lines, with: .foreground, style: style)
            context.stroke(
                Path(ellipseIn: CGRect(x: 14 * sx, y: 5 * sy, width: 4 * sx, height: 4 * sy)),
                with: .foreground,
                lineWidth: 1.8 * min(sx, sy)
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: 8 * sx, y: 15 * sy, width: 4 * sx, height: 4 * sy)),
                with: .foreground,
                lineWidth: 1.8 * min(sx, sy)
            )
        }
    }
}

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
