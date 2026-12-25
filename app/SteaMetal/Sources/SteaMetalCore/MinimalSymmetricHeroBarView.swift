import SwiftUI

// MARK: - Locked Element 02: Minimal Symmetric Hero Bar + On-Demand Info Whisper Pill

/// Production-locked Home Element 02 directly below the Center Stage + Soft Focus + Deep Cast carousel:
/// - Zero always-visible static metadata spec line beneath the title
/// - Centered game title (`42pt` semibold, `-0.042em` tracking)
/// - Dead-center symmetrical flat 2D action row: `[<] [Tune] [ Play / Install ] [i] [>]`
/// - Quiet on-demand Info Whisper Pill toggled via `[i]` or keyboard `I` (pure flat 2D, zero shadow)
public struct MinimalSymmetricHeroBarView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let game: GameLibraryItem
    public let activeIndex: Int
    public let gameCount: Int
    @Binding public var isInfoExpanded: Bool
    public let onStepPrevious: () -> Void
    public let onStepNext: () -> Void
    public var onPlay: (() -> Void)?
    public var onTune: (() -> Void)?

    public init(
        game: GameLibraryItem,
        activeIndex: Int = 0,
        gameCount: Int = 12,
        isInfoExpanded: Binding<Bool>,
        onStepPrevious: @escaping () -> Void,
        onStepNext: @escaping () -> Void,
        onPlay: (() -> Void)? = nil,
        onTune: (() -> Void)? = nil
    ) {
        self.game = game
        self.activeIndex = activeIndex
        self.gameCount = gameCount
        self._isInfoExpanded = isInfoExpanded
        self.onStepPrevious = onStepPrevious
        self.onStepNext = onStepNext
        self.onPlay = onPlay
        self.onTune = onTune
    }

    private var stepState: CarouselStepButtonState {
        CarouselLayoutEngine.stepButtonState(activeIndex: activeIndex, count: gameCount)
    }

    public var body: some View {
        let state = stepState

        VStack(spacing: 0) {
            VStack(spacing: 16) {
                Text(game.title)
                    .font(.system(size: 42, weight: .semibold))
                    .tracking(-1.76)
                    .foregroundStyle(theme.primaryInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)

                // Dead-center symmetrical action row:
                // - 2+ games: [<] (38) [Tune] (42) [Play] [i] (42) [>] (38)
                // - 1 game:   [Tune] (42) [Play] [i] (42) (< and > collapsed cleanly)
                HStack(spacing: 10) {
                    if state.showStepButtons {
                        stepCircleButton(
                            pointsRight: false,
                            isDimmed: state.isPreviousDimmed,
                            accessibilityLabel: "Previous game",
                            action: onStepPrevious
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.72)))
                    }

                    tuneIconButton

                    playPillButton

                    infoIconButton

                    if state.showStepButtons {
                        stepCircleButton(
                            pointsRight: true,
                            isDimmed: state.isNextDimmed,
                            accessibilityLabel: "Next game",
                            action: onStepNext
                        )
                        .transition(.opacity.combined(with: .scale(scale: 0.72)))
                    }
                }
                .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: state)
            }
            .id(game.id)
            .transition(.opacity)

            // Quiet On-Demand Info Whisper Pill (collapsed by default, zero shadow)
            infoWhisperTray
        }
    }

    // MARK: - Symmetrical Controls (Pure Flat 2D, Zero Shadows)

    private func stepCircleButton(
        pointsRight: Bool,
        isDimmed: Bool,
        accessibilityLabel: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HeroChevronGlyph(pointsRight: pointsRight)
                .stroke(
                    theme.primaryInk,
                    style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 15, height: 15)
                .frame(width: 38, height: 38)
                .background(Circle().fill(theme.softActionFill))
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.92))
        .opacity(isDimmed ? CarouselLayoutEngine.dimmedStepOpacity : 1.0)
        .disabled(isDimmed)
        .allowsHitTesting(!isDimmed)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(isDimmed ? "Boundary reached" : "Available")
    }

    private var tuneIconButton: some View {
        Button {
            onTune?()
        } label: {
            HeroSlidersGlyph()
                .frame(width: 16, height: 16)
                .foregroundStyle(theme.primaryInk)
                .frame(width: 42, height: 42)
                .background(Circle().fill(theme.softActionFill))
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.92))
        .accessibilityLabel("Tune")
        .help("Tune")
    }

    private var playPillButton: some View {
        Button {
            onPlay?()
        } label: {
            HStack(spacing: 10) {
                HeroPlayTriangleGlyph()
                    .fill(theme.ctaForeground)
                    .frame(width: 13, height: 13)
                Text(game.primaryActionLabel)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(theme.ctaForeground)
            }
            .padding(.horizontal, 36)
            .padding(.vertical, 12)
            .background(Capsule().fill(theme.ctaBackground))
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.97))
        .accessibilityLabel(game.primaryActionLabel)
    }

    private var infoIconButton: some View {
        Button {
            if isSnapshot {
                isInfoExpanded.toggle()
            } else {
                withAnimation(SteaMetalTheme.Motion.glide) {
                    isInfoExpanded.toggle()
                }
            }
        } label: {
            HeroInfoCircleGlyph()
                .frame(width: 17, height: 17)
                .foregroundStyle(isInfoExpanded ? theme.heroIconActiveInk : theme.primaryInk)
                .frame(width: 42, height: 42)
                .background(
                    Circle()
                        .fill(isInfoExpanded ? theme.heroIconActiveFill : theme.softActionFill)
                )
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.92))
        .accessibilityLabel("Game info")
        .accessibilityValue(isInfoExpanded ? "Expanded" : "Collapsed")
        .help("Info (I)")
    }

    // MARK: - On-Demand Info Whisper Pill

    private var infoWhisperTray: some View {
        HStack {
            Text(game.infoSummary)
                .font(.system(size: 12, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(theme.mutedInk)
                .lineLimit(1)
                .padding(.horizontal, 16)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(theme.pillSurfaceFill)
                        .overlay(
                            Capsule()
                                .strokeBorder(theme.pillSurfaceBorder, lineWidth: 1)
                        )
                )
        }
        .frame(maxHeight: isInfoExpanded ? 44 : 0)
        .padding(.top, isInfoExpanded ? 10 : 0)
        .opacity(isInfoExpanded ? 1 : 0)
        .offset(y: isInfoExpanded ? 0 : -4)
        .clipped()
        .allowsHitTesting(isInfoExpanded)
        .accessibilityHidden(!isInfoExpanded)
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: isInfoExpanded)
    }
}

// MARK: - Crisp Native Vector Glyphs (Exact Prototype Geometry)

private struct HeroPlayTriangleGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 7.0 * sx, y: 4.8 * sy))
        path.addLine(to: CGPoint(x: 19.5 * sx, y: 12.0 * sy))
        path.addLine(to: CGPoint(x: 7.0 * sx, y: 19.2 * sy))
        path.closeSubpath()
        return path
    }
}

private struct HeroChevronGlyph: Shape {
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

private struct HeroSlidersGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let lineWidth = 1.8 * min(sx, sy)

            var lines = Path()
            lines.move(to: CGPoint(x: 4.0 * sx, y: 7.5 * sy))
            lines.addLine(to: CGPoint(x: 14.0 * sx, y: 7.5 * sy))
            lines.move(to: CGPoint(x: 18.0 * sx, y: 7.5 * sy))
            lines.addLine(to: CGPoint(x: 20.0 * sx, y: 7.5 * sy))
            lines.move(to: CGPoint(x: 4.0 * sx, y: 16.5 * sy))
            lines.addLine(to: CGPoint(x: 8.0 * sx, y: 16.5 * sy))
            lines.move(to: CGPoint(x: 12.0 * sx, y: 16.5 * sy))
            lines.addLine(to: CGPoint(x: 20.0 * sx, y: 16.5 * sy))

            context.stroke(
                lines,
                with: .foreground,
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: 13.9 * sx, y: 5.4 * sy, width: 4.2 * sx, height: 4.2 * sy)),
                with: .foreground,
                lineWidth: lineWidth
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: 7.9 * sx, y: 14.4 * sy, width: 4.2 * sx, height: 4.2 * sy)),
                with: .foreground,
                lineWidth: lineWidth
            )
        }
    }
}

private struct HeroInfoCircleGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let unit = min(sx, sy)

            // Outer ring r = 8.8 around (12, 12)
            context.stroke(
                Path(ellipseIn: CGRect(x: 3.2 * sx, y: 3.2 * sy, width: 17.6 * sx, height: 17.6 * sy)),
                with: .foreground,
                lineWidth: 1.75 * unit
            )

            // Stem M12 11.2 V16
            var stem = Path()
            stem.move(to: CGPoint(x: 12.0 * sx, y: 11.2 * sy))
            stem.addLine(to: CGPoint(x: 12.0 * sx, y: 16.0 * sy))
            context.stroke(
                stem,
                with: .foreground,
                style: StrokeStyle(lineWidth: 1.85 * unit, lineCap: .round)
            )

            // Dot cx=12, cy=8.1, r=1.05
            context.fill(
                Path(ellipseIn: CGRect(x: 10.95 * sx, y: 7.05 * sy, width: 2.1 * sx, height: 2.1 * sy)),
                with: .foreground
            )
        }
    }
}
