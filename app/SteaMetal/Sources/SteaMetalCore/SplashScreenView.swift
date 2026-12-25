import SwiftUI

// MARK: - Choreographed Splash Screen Animation (Steam Mark Appearing -> Machined Titanium "M" Locking In)

/// Pure timing math for the deliberate, slow, Apple-hardware-grade SteaMetal splash choreography.
/// Phase 1 (0.00...0.38): Obsidian disc settles + pure white Steam crank emerges cleanly at center.
/// Phase 2 (0.38...0.74): Left & right titanium M pillars glide inward symmetrically, carving the
///                         6.8pt destinationOut halo around the floating Steam crank.
/// Phase 3 (0.74...1.00): Perimeter ring finishes + crisp "SteaMetal" wordmark resolves beneath.
public struct SplashChoreographyFrame: Sendable, Equatable {
    public let discOpacity: Double
    public let discScale: CGFloat
    public let crankOpacity: Double
    public let crankScale: CGFloat
    public let crankOffsetY: CGFloat
    public let pillarsOpacity: Double
    public let leftPillarOffsetX: CGFloat
    public let rightPillarOffsetX: CGFloat
    public let pillarOffsetY: CGFloat
    public let ringTrim: CGFloat
    public let wordmarkOpacity: Double
    public let wordmarkOffsetY: CGFloat

    public static func evaluate(progress raw: Double) -> SplashChoreographyFrame {
        let p = max(0.0, min(1.0, raw))

        // Phase 1: Disc + pure white Steam crank emerge first
        let discT = easeOutQuint(segment(p, start: 0.00, end: 0.22))
        let crankT = easeOutQuint(segment(p, start: 0.08, end: 0.40))

        // Phase 2: Machined titanium M pillars glide deliberately inward and lock around the crank
        let mT = easeOutExpo(segment(p, start: 0.36, end: 0.76))

        // Phase 3: Quiet perimeter ring + wordmark settle
        let ringT = easeOutCubic(segment(p, start: 0.56, end: 0.88))
        let textT = easeOutQuint(segment(p, start: 0.68, end: 0.96))

        return SplashChoreographyFrame(
            discOpacity: discT,
            discScale: CGFloat(0.92 + 0.08 * discT),
            crankOpacity: crankT,
            crankScale: CGFloat(0.84 + 0.16 * crankT),
            crankOffsetY: CGFloat(6.0 * (1.0 - crankT)),
            pillarsOpacity: mT,
            leftPillarOffsetX: CGFloat(-22.0 * (1.0 - mT)),
            rightPillarOffsetX: CGFloat(22.0 * (1.0 - mT)),
            pillarOffsetY: CGFloat(10.0 * (1.0 - mT)),
            ringTrim: CGFloat(ringT),
            wordmarkOpacity: textT,
            wordmarkOffsetY: CGFloat(8.0 * (1.0 - textT))
        )
    }

    @inline(__always)
    private static func segment(_ p: Double, start: Double, end: Double) -> Double {
        guard end > start else { return p >= end ? 1.0 : 0.0 }
        return max(0.0, min(1.0, (p - start) / (end - start)))
    }

    @inline(__always)
    private static func easeOutCubic(_ x: Double) -> Double {
        1.0 - pow(1.0 - x, 3.0)
    }

    @inline(__always)
    private static func easeOutQuint(_ x: Double) -> Double {
        1.0 - pow(1.0 - x, 5.0)
    }

    @inline(__always)
    private static func easeOutExpo(_ x: Double) -> Double {
        x >= 1.0 ? 1.0 : 1.0 - pow(2.0, -9.0 * x)
    }
}

/// Pure flat 2D Splash Screen View presenting the Steam crank first, then locking the machined titanium M.
public struct SplashScreenView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let durationSeconds: Double
    public let fixedProgress: Double?
    public let onComplete: (() -> Void)?

    @State private var startDate = Date()
    @State private var hasFiredCompletion = false

    public init(
        durationSeconds: Double = 2.25,
        fixedProgress: Double? = nil,
        onComplete: (() -> Void)? = nil
    ) {
        self.durationSeconds = durationSeconds
        self.fixedProgress = fixedProgress
        self.onComplete = onComplete
    }

    public var body: some View {
        Group {
            if let fixedProgress {
                splashContent(progress: fixedProgress)
            } else if isSnapshot {
                splashContent(progress: 1.0)
            } else {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                    let progress = min(1.0, elapsed / max(0.4, durationSeconds))
                    splashContent(progress: progress)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(theme.canvasBackground.ignoresSafeArea())
        .onAppear {
            guard fixedProgress == nil, !isSnapshot, !hasFiredCompletion else { return }
            hasFiredCompletion = true
            Task { @MainActor in
                let holdMs = Int((durationSeconds + 0.35) * 1000.0)
                try? await Task.sleep(for: .milliseconds(holdMs))
                onComplete?()
            }
        }
    }

    private func splashContent(progress: Double) -> some View {
        let frame = SplashChoreographyFrame.evaluate(progress: progress)

        return VStack(spacing: 22) {
            ChoreographedBrandEmblemCanvas(frame: frame, size: 112)
                .frame(width: 112, height: 112)

            Text("SteaMetal")
                .font(.system(size: 22, weight: .semibold))
                .tracking(-0.66)
                .foregroundStyle(theme.primaryInk)
                .opacity(frame.wordmarkOpacity)
                .offset(y: frame.wordmarkOffsetY)
        }
    }
}

/// Zero-allocation Canvas renderer using cached `BrandIconGeometry` paths for 120 Hz splash playback.
public struct ChoreographedBrandEmblemCanvas: View {
    public let frame: SplashChoreographyFrame
    public let size: CGFloat

    public init(frame: SplashChoreographyFrame, size: CGFloat = 112) {
        self.frame = frame
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let unit = side / 120.0
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.translateBy(x: dx, y: dy)
            context.scaleBy(x: unit, y: unit)

            let discRect = CGRect(x: 60 - 58.2, y: 60 - 58.2, width: 116.4, height: 116.4)
            let discPath = Path(ellipseIn: discRect)

            // 1. Subtle Two-Tone Obsidian Disc
            context.drawLayer { discCtx in
                discCtx.opacity = frame.discOpacity
                discCtx.translateBy(x: 60, y: 60)
                discCtx.scaleBy(x: frame.discScale, y: frame.discScale)
                discCtx.translateBy(x: -60, y: -60)

                let discGradient = Gradient(colors: [
                    Color(hex: 0x1B1E26),
                    Color(hex: 0x0C0E13)
                ])
                discCtx.fill(
                    discPath,
                    with: .linearGradient(
                        discGradient,
                        startPoint: CGPoint(x: 16, y: 8),
                        endPoint: CGPoint(x: 104, y: 112)
                    )
                )
            }

            // 2. Clipped Emblem Geometry: Steam Crank First -> Titanium M Locking Around It
            let zoomScale: CGFloat = 1.07
            let ratio: CGFloat = 58.2 / 46.5
            let innerScale = zoomScale * ratio
            let ty = min(2.5, 43.5 - 30.8 * zoomScale) * ratio

            let mainColor = Color(hex: 0xCAD0DC)
            let crankColor = Color.white

            context.drawLayer { clipped in
                clipped.clip(to: discPath)
                clipped.translateBy(x: 60, y: 60 + ty)
                clipped.scaleBy(x: innerScale, y: innerScale)
                clipped.translateBy(x: -60, y: -60)

                // Phase 2: Machined titanium M pillars gliding inward with 6.8pt halo cutout around crank
                if frame.pillarsOpacity > 0.001 {
                    clipped.drawLayer { pillars in
                        pillars.opacity = frame.pillarsOpacity

                        var leftCtx = pillars
                        leftCtx.translateBy(x: frame.leftPillarOffsetX, y: frame.pillarOffsetY)
                        leftCtx.fill(BrandIconGeometry.cachedLeftPillar, with: .color(mainColor))

                        var rightCtx = pillars
                        rightCtx.translateBy(x: frame.rightPillarOffsetX, y: frame.pillarOffsetY)
                        rightCtx.fill(BrandIconGeometry.cachedRightPillar, with: .color(mainColor))

                        pillars.blendMode = .destinationOut
                        pillars.fill(BrandIconGeometry.cachedCrankSilhouette, with: .color(.black))
                        pillars.stroke(
                            BrandIconGeometry.cachedCrankSilhouette,
                            with: .color(.black),
                            style: StrokeStyle(lineWidth: 6.8, lineCap: .round, lineJoin: .round)
                        )
                    }
                }

                // Phase 1: Pure white floating Steam piston crank appearing first
                if frame.crankOpacity > 0.001 {
                    clipped.drawLayer { crank in
                        crank.opacity = frame.crankOpacity
                        crank.translateBy(x: 65, y: 62 + frame.crankOffsetY)
                        crank.scaleBy(x: frame.crankScale, y: frame.crankScale)
                        crank.translateBy(x: -65, y: -62)

                        crank.fill(BrandIconGeometry.cachedCrankSilhouette, with: .color(crankColor))
                        crank.blendMode = .destinationOut
                        crank.fill(BrandIconGeometry.cachedLowerJointHole, with: .color(.black))
                        crank.fill(BrandIconGeometry.cachedUpperJointCutout, with: .color(.black))
                        crank.blendMode = .normal
                        crank.fill(BrandIconGeometry.cachedUpperJointCenterDot, with: .color(crankColor))
                    }
                }
            }

            // 3. Quiet perimeter hairline ring completing gently around the emblem
            if frame.ringTrim > 0.001 {
                let ringArc = discPath.trimmedPath(from: 0, to: frame.ringTrim)
                context.stroke(
                    ringArc,
                    with: .color(Color.white.opacity(0.18)),
                    style: StrokeStyle(lineWidth: 1.8, lineCap: .round)
                )
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}
