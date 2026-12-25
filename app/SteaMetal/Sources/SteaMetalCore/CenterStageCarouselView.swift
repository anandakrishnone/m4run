import SwiftUI
import AppKit

// MARK: - Locked Center Stage + Soft Focus + Deep Cast Carousel

/// Production-locked Home Center Stage Carousel:
/// - Mathematically dead-center 16:9 active hero card (`28pt` continuous corners)
/// - Soft Focus optical recession on flanks (`abs == 1, 2`: blur, multiplicative dim, desaturation)
/// - Directional Cast-Shadow Recession Veil darkest where each flank tucks behind the hero
/// - Locked Deep Cast 4-layer theatrical Z-projection shadow overhanging recessed side cards
/// - Soft horizontal 9% stage edge fade, click-to-focus, trackpad scroll wheel, and arrow keys
public struct CenterStageCarouselView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let games: [GameLibraryItem]
    @Binding public var activeIndex: Int
    /// Optional outer window width matching `window.innerWidth` for responsive flank spacing.
    public var referenceWindowWidth: CGFloat?
    /// External 14pt damped spring rubber-band nudge applied when hitting bounded deck edges.
    public var boundaryBounceOffset: CGFloat
    public var onSelectActiveCard: ((GameLibraryItem) -> Void)?

    @State private var hoveredIndex: Int?
    @State private var internalBounceOffset: CGFloat = 0
    @State private var bounceResetTask: Task<Void, Never>?

    /// Extra vertical overhang padding so the Deep Cast bottom shadow fades to zero
    /// without hitting a hard clip edge inside the horizontal edge-fade mask.
    private static let shadowVerticalBleed: CGFloat = 40.0

    public init(
        games: [GameLibraryItem],
        activeIndex: Binding<Int>,
        referenceWindowWidth: CGFloat? = nil,
        boundaryBounceOffset: CGFloat = 0,
        onSelectActiveCard: ((GameLibraryItem) -> Void)? = nil
    ) {
        self.games = games
        self._activeIndex = activeIndex
        self.referenceWindowWidth = referenceWindowWidth
        self.boundaryBounceOffset = boundaryBounceOffset
        self.onSelectActiveCard = onSelectActiveCard
    }

    public var body: some View {
        GeometryReader { proxy in
            let stageW = max(320, proxy.size.width)
            let layoutViewportW = max(stageW, referenceWindowWidth ?? stageW)
            let stageH = CarouselLayoutEngine.stageHeight(for: layoutViewportW)
            let cardSize = CarouselLayoutEngine.cardSize(for: layoutViewportW)
            let centerY = stageH * CarouselLayoutEngine.verticalAnchorRatio + Self.shadowVerticalBleed
            let safeActiveIndex = games.isEmpty ? 0 : max(0, min(games.count - 1, activeIndex))
            let totalBounceX = isSnapshot ? 0 : (boundaryBounceOffset + internalBounceOffset)

            ZStack {
                ForEach(Array(games.enumerated()), id: \.element.id) { idx, game in
                    let layout = CarouselLayoutEngine.layout(
                        index: idx,
                        activeIndex: safeActiveIndex,
                        count: games.count,
                        viewportWidth: layoutViewportW,
                        isDark: theme.isDark
                    )

                    if layout.absDistance <= 3 || !isSnapshot {
                        CenterStageCarouselCard(
                            game: game,
                            cardSize: cardSize,
                            layout: layout,
                            isHovered: hoveredIndex == idx && !layout.isActive,
                            isDark: theme.isDark,
                            onTap: {
                                if layout.isActive {
                                    onSelectActiveCard?(game)
                                } else {
                                    selectGame(idx)
                                }
                            }
                        )
                        .scaleEffect(layout.scale)
                        .opacity(layout.opacity)
                        .allowsHitTesting(layout.isInteractive)
                        .onHover { hovering in
                            guard !isSnapshot, layout.isInteractive else { return }
                            withAnimation(SteaMetalTheme.Motion.expand) {
                                if hovering {
                                    hoveredIndex = idx
                                } else if hoveredIndex == idx {
                                    hoveredIndex = nil
                                }
                            }
                        }
                        .position(
                            x: stageW * 0.5 + layout.offsetX,
                            y: centerY + layout.offsetY
                        )
                        .zIndex(layout.zIndex)
                        .animation(
                            (isSnapshot || layout.suppressTransition) ? nil : SteaMetalTheme.Motion.carouselGlide,
                            value: activeIndex
                        )
                    }
                }
            }
            .frame(width: stageW, height: stageH + Self.shadowVerticalBleed * 2.0)
            // Flatten the Z-ordered cards before masking so flank 1 cleanly occludes flank 2 inside the edge fade
            .compositingGroup()
            .mask(
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.0),
                        .init(color: .black, location: CarouselLayoutEngine.edgeFadeStop),
                        .init(color: .black, location: 1.0 - CarouselLayoutEngine.edgeFadeStop),
                        .init(color: .clear, location: 1.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .overlay {
                if !isSnapshot {
                    CarouselScrollWheelCatcher { direction in
                        step(direction)
                    }
                }
            }
            .offset(x: totalBounceX, y: -Self.shadowVerticalBleed)
            .animation(isSnapshot ? nil : SteaMetalTheme.Motion.carouselGlide, value: totalBounceX)
        }
        .frame(height: 404)
        .focusable()
        .focusEffectDisabled()
        .onKeyPress(.leftArrow) {
            step(-1)
            return .handled
        }
        .onKeyPress(.rightArrow) {
            step(1)
            return .handled
        }
    }

    private func selectGame(_ index: Int) {
        guard index != activeIndex, games.indices.contains(index) else { return }
        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
            activeIndex = index
        }
    }

    private func step(_ delta: Int) {
        guard !games.isEmpty else { return }
        let outcome = CarouselLayoutEngine.resolveStep(
            current: activeIndex,
            delta: delta,
            count: games.count
        )
        if outcome.hitBoundary {
            triggerBoundaryBounce(outcome.bounceOffsetX)
            return
        }
        selectGame(outcome.nextIndex)
    }

    private func triggerBoundaryBounce(_ offsetX: CGFloat) {
        guard !isSnapshot else { return }
        bounceResetTask?.cancel()
        withAnimation(SteaMetalTheme.Motion.carouselGlide) {
            internalBounceOffset = offsetX
        }
        bounceResetTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            withAnimation(SteaMetalTheme.Motion.carouselGlide) {
                internalBounceOffset = 0
            }
        }
    }
}

// MARK: - Individual Carousel Card with Locked Deep Cast & Soft Focus

private struct CenterStageCarouselCard: View {
    let game: GameLibraryItem
    let cardSize: CGSize
    let layout: CarouselCardLayout
    let isHovered: Bool
    let isDark: Bool
    let onTap: () -> Void

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DeepCastElevation.cornerRadius, style: .continuous)
    }

    var body: some View {
        ZStack {
            // Locked Deep Cast 4-layer shadow backdrop strictly behind the opaque active card
            if layout.isActive {
                DeepCastShadowBackdrop(
                    cardSize: cardSize,
                    cornerRadius: DeepCastElevation.cornerRadius,
                    layers: DeepCastElevation.layers(isDark: isDark)
                )
                .allowsHitTesting(false)
            }

            // Clipped 16:9 artwork + Soft Focus + Directional Cast-Shadow Recession Veil
            ZStack {
                GameCoverArtView(game: game)
                    .frame(width: cardSize.width, height: cardSize.height)
                    .blur(radius: layout.blurRadius, opaque: true)
                    .colorMultiply(Color(white: layout.brightnessMultiplier))
                    .saturation(layout.saturation)

                if !layout.isActive {
                    DirectionalCastVeil(isLeftFlank: layout.isLeftFlank, isDark: isDark)
                        .opacity(isHovered ? layout.hoverVeilOpacity : layout.veilOpacity)
                        .allowsHitTesting(false)
                }
            }
            .frame(width: cardSize.width, height: cardSize.height)
            .clipShape(cardShape)
            .overlay {
                if layout.isActive {
                    ActiveTopSpecularRim(
                        cornerRadius: DeepCastElevation.cornerRadius,
                        color: DeepCastElevation.topSpecularRimColor(isDark: isDark)
                    )
                    .allowsHitTesting(false)
                }
            }
            .overlay {
                cardShape
                    .strokeBorder(
                        layout.isActive ? DeepCastElevation.activeBorderColor(isDark: isDark) : .clear,
                        lineWidth: DeepCastElevation.activeBorderWidth
                    )
                    .allowsHitTesting(false)
            }
            .contentShape(cardShape)
            .onTapGesture(perform: onTap)
        }
        .frame(width: cardSize.width, height: cardSize.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(game.title)
        .accessibilityValue(layout.isActive ? "Selected" : "Recessed")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Deep Cast Multi-Layer Shadow Backdrop

/// Renders all 4 CSS negative-spread Deep Cast shadow layers without mutating card bounds.
/// Each caster sits strictly inside the opaque hero card (`insetAmount = -spread`), so only
/// the theatrical cast shadows emerge cleanly beneath and laterally over the recessed flanks.
private struct DeepCastShadowBackdrop: View {
    let cardSize: CGSize
    let cornerRadius: CGFloat
    let layers: [DeepCastShadowLayer]

    var body: some View {
        ZStack {
            ForEach(Array(layers.enumerated()), id: \.offset) { _, layer in
                let w = max(1, cardSize.width - layer.insetAmount * 2.0)
                let h = max(1, cardSize.height - layer.insetAmount * 2.0)
                let r = max(0, cornerRadius - layer.insetAmount)

                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(Color.black)
                    .frame(width: w, height: h)
                    .shadow(
                        color: layer.color,
                        radius: layer.shadowRadius,
                        x: layer.offsetX,
                        y: layer.offsetY
                    )
            }
        }
    }
}

// MARK: - Directional Cast-Shadow Recession Veil

/// Darkest along the inner edge tucked directly behind the overhanging front hero card.
private struct DirectionalCastVeil: View {
    let isLeftFlank: Bool
    let isDark: Bool

    var body: some View {
        let base = isDark
            ? Color(red: 6.0 / 255.0, green: 8.0 / 255.0, blue: 12.0 / 255.0)
            : Color(red: 12.0 / 255.0, green: 15.0 / 255.0, blue: 22.0 / 255.0)

        LinearGradient(
            stops: [
                .init(color: base.opacity(0.16), location: 0.0),
                .init(color: base.opacity(0.48), location: 0.56),
                .init(color: base.opacity(0.88), location: 1.0)
            ],
            startPoint: isLeftFlank ? .leading : .trailing,
            endPoint: isLeftFlank ? .trailing : .leading
        )
    }
}

// MARK: - Exact 1pt Inset Top Specular Rim (`inset 0 1px 0`)

private struct ActiveTopSpecularRim: View {
    let cornerRadius: CGFloat
    let color: Color

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        ZStack {
            shape.fill(color)
            shape
                .fill(Color.black)
                .offset(y: 1.0)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .clipShape(shape)
    }
}

// MARK: - Native macOS Trackpad & Mouse Wheel Swipe Catcher

private struct CarouselScrollWheelCatcher: NSViewRepresentable {
    let onStep: (Int) -> Void

    func makeNSView(context: Context) -> ScrollWheelReceiverView {
        let view = ScrollWheelReceiverView()
        view.onStep = onStep
        return view
    }

    func updateNSView(_ nsView: ScrollWheelReceiverView, context: Context) {
        nsView.onStep = onStep
    }
}

private final class ScrollWheelReceiverView: NSView {
    var onStep: ((Int) -> Void)?
    private var monitor: Any?
    private var lastStepTimestamp: TimeInterval = 0

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            removeMonitor()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeMonitor()
        guard window != nil else { return }

        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = self.window, event.window === window else {
                return event
            }
            let localPoint = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(localPoint) else {
                return event
            }

            let dx = -event.scrollingDeltaX
            let dy = -event.scrollingDeltaY
            let delta = abs(dx) > abs(dy) ? dx : dy
            guard abs(delta) >= CarouselLayoutEngine.wheelThreshold else {
                return event
            }

            let now = ProcessInfo.processInfo.systemUptime * 1000.0
            if now - self.lastStepTimestamp >= CarouselLayoutEngine.wheelThrottleMs {
                self.lastStepTimestamp = now
                let direction = delta > 0 ? 1 : -1
                Task { @MainActor [weak self] in
                    self?.onStep?(direction)
                }
            }
            return nil
        }
    }

    private func removeMonitor() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
    }
}
