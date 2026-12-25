import SwiftUI

/// Locked 60fps continuous Tuck Lid password visibility eye glyph.
/// openness = 0: resting curved lid + 3 delicate lashes (password hidden).
/// openness = 1: open eye + circular iris (password visible).
public struct TuckLidEyeView: View, @MainActor Animatable {
    public var openness: CGFloat
    public var size: CGFloat
    public var color: Color

    public var animatableData: CGFloat {
        get { openness }
        set { openness = newValue }
    }

    public init(openness: CGFloat, size: CGFloat = 18, color: Color = .primary) {
        self.openness = openness
        self.size = size
        self.color = color
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let unit = side / 24.0
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.translateBy(x: dx, y: dy)
            context.scaleBy(x: unit, y: unit)

            let c = max(0, min(1, openness))
            let s = 1.0 - c
            let upperY = 16.6 - 11.1 * c
            let lowerY = 16.6 + 1.8 * c
            let endY = 10.6 + 1.4 * c
            let lash = max(0, (s - 0.15) / 0.85)
            let irisT = max(0, (c - 0.22) / 0.78)

            let lidStyle = StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)

            var lowerPath = Path()
            lowerPath.move(to: CGPoint(x: 2.8, y: endY))
            lowerPath.addQuadCurve(to: CGPoint(x: 21.2, y: endY), control: CGPoint(x: 12.0, y: lowerY))
            context.stroke(lowerPath, with: .color(color), style: lidStyle)

            var upperPath = Path()
            upperPath.move(to: CGPoint(x: 2.8, y: endY))
            upperPath.addQuadCurve(to: CGPoint(x: 21.2, y: endY), control: CGPoint(x: 12.0, y: upperY))
            context.stroke(upperPath, with: .color(color), style: lidStyle)

            if irisT > 0.02 {
                let r = 2.3 * irisT
                let cy = 13.2 - 1.2 * irisT
                let irisRect = CGRect(x: 12.0 - r, y: cy - r, width: r * 2, height: r * 2)
                context.fill(Path(ellipseIn: irisRect), with: .color(color))
            }

            if lash > 0.02 {
                let lashStyle = StrokeStyle(lineWidth: 1.5, lineCap: .round)
                var lashPath = Path()

                // Center lash
                lashPath.move(to: CGPoint(x: 12.0, y: 14.1))
                lashPath.addLine(to: CGPoint(x: 12.0, y: 14.1 + 3.0 * lash))

                // Left lash
                lashPath.move(to: CGPoint(x: 7.2, y: 13.2))
                lashPath.addLine(to: CGPoint(x: 7.2 - 1.5 * lash, y: 13.2 + 2.5 * lash))

                // Right lash
                lashPath.move(to: CGPoint(x: 16.8, y: 13.2))
                lashPath.addLine(to: CGPoint(x: 16.8 + 1.5 * lash, y: 13.2 + 2.5 * lash))

                context.stroke(lashPath, with: .color(color.opacity(lash)), style: lashStyle)
            }
        }
        .frame(width: size, height: size)
    }
}
