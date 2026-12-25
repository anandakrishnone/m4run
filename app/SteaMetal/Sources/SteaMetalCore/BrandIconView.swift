import SwiftUI

/// Canonical locked 1.07x pure round SteaMetal circular brand icon.
/// Subtle Two-Tone palette: obsidian disc (#1b1e26 to #0c0e13), cool-grey outer M pillars (#cad0dc),
/// floating pure white Steam crank (#ffffff), destinationOut 6.8pt halo gap, and quiet perimeter ring.
public struct BrandIconView: View, @MainActor Animatable {
    public var size: CGFloat
    public var zoomScale: CGFloat
    /// 0.0 = locked assembled position, 1.0 = exploded spring assembly preview.
    public var assemblyOffset: CGFloat

    public var animatableData: CGFloat {
        get { assemblyOffset }
        set { assemblyOffset = newValue }
    }

    public init(size: CGFloat = 44, zoomScale: CGFloat = 1.07, assemblyOffset: CGFloat = 0) {
        self.size = size
        self.zoomScale = zoomScale
        self.assemblyOffset = assemblyOffset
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

            // 1. Filled circular Subtle Two-Tone obsidian disc (zero outer square box)
            let discGradient = Gradient(colors: [
                Color(hex: 0x1B1E26),
                Color(hex: 0x0C0E13)
            ])
            context.fill(
                discPath,
                with: .linearGradient(
                    discGradient,
                    startPoint: CGPoint(x: 16, y: 8),
                    endPoint: CGPoint(x: 104, y: 112)
                )
            )

            // 2. Clipped 3-piece detached M + floating Steam crank geometry
            let ratio: CGFloat = 58.2 / 46.5
            let innerScale = zoomScale * ratio
            let ty = min(2.5, 43.5 - 30.8 * zoomScale) * ratio

            let pieceLeft = BrandIconGeometry.cachedLeftPillar
            let pieceRight = BrandIconGeometry.cachedRightPillar
            let crankSilhouette = BrandIconGeometry.cachedCrankSilhouette

            let mainColor = Color(hex: 0xCAD0DC)
            let crankColor = Color.white
            let p = max(0, min(1, assemblyOffset))

            context.drawLayer { clipped in
                clipped.clip(to: discPath)
                clipped.translateBy(x: 60, y: 60 + ty)
                clipped.scaleBy(x: innerScale, y: innerScale)
                clipped.translateBy(x: -60, y: -60)

                // Outer M pillars layer with destinationOut 6.8pt halo gap punched around the crank
                clipped.drawLayer { pillars in
                    var leftCtx = pillars
                    leftCtx.opacity = 1.0 - 0.28 * p
                    leftCtx.translateBy(x: -8.0 * p, y: 6.0 * p)
                    leftCtx.fill(pieceLeft, with: .color(mainColor))

                    var rightCtx = pillars
                    rightCtx.opacity = 1.0 - 0.28 * p
                    rightCtx.translateBy(x: 8.0 * p, y: 6.0 * p)
                    rightCtx.fill(pieceRight, with: .color(mainColor))

                    // Exact SVG cut mask: fill + 6.8 round stroke destinationOut
                    pillars.blendMode = .destinationOut
                    pillars.fill(crankSilhouette, with: .color(.black))
                    pillars.stroke(
                        crankSilhouette,
                        with: .color(.black),
                        style: StrokeStyle(lineWidth: 6.8, lineCap: .round, lineJoin: .round)
                    )
                }

                // Floating pure white Steam crank layer with hollow lower joint + bullseye upper joint
                clipped.drawLayer { crank in
                    crank.opacity = 1.0 - 0.15 * p
                    let crankScale = 1.0 - 0.08 * p
                    crank.translateBy(x: 65, y: 62 - 9.0 * p)
                    crank.scaleBy(x: crankScale, y: crankScale)
                    crank.translateBy(x: -65, y: -62)

                    crank.fill(crankSilhouette, with: .color(crankColor))

                    // Punch inner joint apertures (cached static paths: zero per-frame allocations)
                    crank.blendMode = .destinationOut
                    crank.fill(BrandIconGeometry.cachedLowerJointHole, with: .color(.black))
                    crank.fill(BrandIconGeometry.cachedUpperJointCutout, with: .color(.black))

                    // Restore solid center dot inside upper joint ring
                    crank.blendMode = .normal
                    crank.fill(BrandIconGeometry.cachedUpperJointCenterDot, with: .color(crankColor))
                }
            }

            // 3. Quiet perimeter hairline ring
            context.stroke(
                discPath,
                with: .color(Color.white.opacity(0.18)),
                style: StrokeStyle(lineWidth: 1.8)
            )
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// Interactive wrapper that triggers the 3-piece spring assembly animation on tap.
public struct InteractiveBrandIconView: View {
    public let size: CGFloat
    @State private var assemblyOffset: CGFloat = 0

    public init(size: CGFloat = 44) {
        self.size = size
    }

    public var body: some View {
        BrandIconView(size: size, assemblyOffset: assemblyOffset)
            .contentShape(Circle())
            .onTapGesture {
                triggerAssembly()
            }
    }

    public func triggerAssembly() {
        withAnimation(SteaMetalTheme.Motion.tactile) {
            assemblyOffset = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(240))
            withAnimation(SteaMetalTheme.Motion.assembly) {
                assemblyOffset = 0.0
            }
        }
    }
}

/// Exact 120x120 vector coordinates matching the locked SteaMetal mark.
/// Loop 10: Static cached immutable paths guarantee zero Path allocations during 120 Hz Canvas animation.
public enum BrandIconGeometry {
    public static let cachedLeftPillar: Path = leftPillarPath()
    public static let cachedRightPillar: Path = rightPillarPath()
    public static let cachedCrankSilhouette: Path = crankSilhouettePath()
    public static let cachedLowerJointHole: Path = lowerJointHole()
    public static let cachedUpperJointCutout: Path = upperJointCutout()
    public static let cachedUpperJointCenterDot: Path = upperJointCenterDot()

    public static func leftPillarPath() -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 10, y: 132))
        path.addLine(to: CGPoint(x: 10, y: 29))
        path.addLine(to: CGPoint(x: 38.4, y: 29))
        path.addCurve(
            to: CGPoint(x: 43.7, y: 32.3),
            control1: CGPoint(x: 40.7, y: 29),
            control2: CGPoint(x: 42.6, y: 30.2)
        )
        path.addLine(to: CGPoint(x: 61.5, y: 67.5))
        path.addLine(to: CGPoint(x: 50.5, y: 82))
        path.addLine(to: CGPoint(x: 40, y: 57.5))
        path.addLine(to: CGPoint(x: 40, y: 132))
        path.closeSubpath()
        return path
    }

    public static func rightPillarPath() -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 67.6, y: 37.6))
        path.addLine(to: CGPoint(x: 71.8, y: 30.8))
        path.addCurve(
            to: CGPoint(x: 75.5, y: 29),
            control1: CGPoint(x: 72.7, y: 29.6),
            control2: CGPoint(x: 74.0, y: 29)
        )
        path.addLine(to: CGPoint(x: 110, y: 29))
        path.addLine(to: CGPoint(x: 110, y: 132))
        path.addLine(to: CGPoint(x: 80, y: 132))
        path.addLine(to: CGPoint(x: 80, y: 58.5))
        path.closeSubpath()
        return path
    }

    public static func crankSilhouettePath() -> Path {
        var path = Path()
        path.addEllipse(in: CGRect(x: 58.2 - 14.0, y: 76.8 - 14.0, width: 28.0, height: 28.0))
        path.addEllipse(in: CGRect(x: 75.2 - 10.2, y: 49.2 - 10.2, width: 20.4, height: 20.4))

        var arm = Path()
        arm.move(to: CGPoint(x: 49.4, y: 71.4))
        arm.addQuadCurve(to: CGPoint(x: 68.8, y: 45.2), control: CGPoint(x: 60.2, y: 59.2))
        arm.addLine(to: CGPoint(x: 81.6, y: 53.0))
        arm.addQuadCurve(to: CGPoint(x: 67.2, y: 82.0), control: CGPoint(x: 73.6, y: 67.2))
        arm.closeSubpath()

        path.addPath(arm)
        return path
    }

    public static func lowerJointHole() -> Path {
        Path(ellipseIn: CGRect(x: 58.2 - 6.2, y: 76.8 - 6.2, width: 12.4, height: 12.4))
    }

    public static func upperJointCutout() -> Path {
        Path(ellipseIn: CGRect(x: 75.2 - 6.4, y: 49.2 - 6.4, width: 12.8, height: 12.8))
    }

    public static func upperJointCenterDot() -> Path {
        Path(ellipseIn: CGRect(x: 75.2 - 3.4, y: 49.2 - 3.4, width: 6.8, height: 6.8))
    }
}
