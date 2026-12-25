import SwiftUI

// MARK: - Locked Official Bootstrap Icons `bi:controller` Vector Geometry (MIT)

/// Exact official Bootstrap Icons `bi:controller` geometry (`viewBox 0 0 16 16`).
/// Contoured gamepad shell with raised L/R shoulder triggers, hollow even-odd outline cutout,
/// 4-way D-pad, and 4-button face diamond.
public enum BootstrapControllerIconGeometry {
    public static let viewBoxSize: CGFloat = 16.0

    /// Locked optical scale inside the 36x36 circular header button (`36 * 0.72 * 0.82 = 21.25pt`).
    public static let lockedHeaderIconSize: CGFloat = 21.25

    /// Path 1: 4 face buttons + 4-way D-pad cross.
    public static let controlsSVGPath: String =
        "M11.5 6.027a.5.5 0 1 1-1 0a.5.5 0 0 1 1 0m-1.5 1.5a.5.5 0 1 0 0-1a.5.5 0 0 0 0 1m2.5-.5a.5.5 0 1 1-1 0a.5.5 0 0 1 1 0m-1.5 1.5a.5.5 0 1 0 0-1a.5.5 0 0 0 0 1m-6.5-3h1v1h1v1h-1v1h-1v-1h-1v-1h1z"

    /// Path 2: Contoured outer gamepad shell + raised L/R shoulder triggers + inner cutout subpath.
    public static let shellSVGPath: String =
        "M3.051 3.26a.5.5 0 0 1 .354-.613l1.932-.518a.5.5 0 0 1 .62.39c.655-.079 1.35-.117 2.043-.117c.72 0 1.443.041 2.12.126a.5.5 0 0 1 .622-.399l1.932.518a.5.5 0 0 1 .306.729q.211.136.373.297c.408.408.78 1.05 1.095 1.772c.32.733.599 1.591.805 2.466s.34 1.78.364 2.606c.024.816-.059 1.602-.328 2.21a1.42 1.42 0 0 1-1.445.83c-.636-.067-1.115-.394-1.513-.773c-.245-.232-.496-.526-.739-.808c-.126-.148-.25-.292-.368-.423c-.728-.804-1.597-1.527-3.224-1.527s-2.496.723-3.224 1.527c-.119.131-.242.275-.368.423c-.243.282-.494.575-.739.808c-.398.38-.877.706-1.513.773a1.42 1.42 0 0 1-1.445-.83c-.27-.608-.352-1.395-.329-2.21c.024-.826.16-1.73.365-2.606c.206-.875.486-1.733.805-2.466c.315-.722.687-1.364 1.094-1.772a2.3 2.3 0 0 1 .433-.335l-.028-.079zm2.036.412c-.877.185-1.469.443-1.733.708c-.276.276-.587.783-.885 1.465a14 14 0 0 0-.748 2.295a12.4 12.4 0 0 0-.339 2.406c-.022.755.062 1.368.243 1.776a.42.42 0 0 0 .426.24c.327-.034.61-.199.929-.502c.212-.202.4-.423.615-.674c.133-.156.276-.323.44-.504C4.861 9.969 5.978 9.027 8 9.027s3.139.942 3.965 1.855c.164.181.307.348.44.504c.214.251.403.472.615.674c.318.303.601.468.929.503a.42.42 0 0 0 .426-.241c.18-.408.265-1.02.243-1.776a12.4 12.4 0 0 0-.339-2.406a14 14 0 0 0-.748-2.295c-.298-.682-.61-1.19-.885-1.465c-.264-.265-.856-.523-1.733-.708c-.85-.179-1.877-.27-2.913-.27s-2.063.091-2.913.27"

    public static let controlsPath: Path = SVGPathParser.parse(controlsSVGPath)
    public static let shellPath: Path = SVGPathParser.parse(shellSVGPath)

    public static var combinedBoundingRect: CGRect {
        controlsPath.boundingRect.union(shellPath.boundingRect)
    }
}

/// Crisp native vector view rendering the locked `Bootstrap Sculpt` (`bi:controller`) glyph.
/// Automatically inherits `foregroundStyle` (Obsidian Dark `#f4f5f7` / Ceramic Light `#101217`)
/// and fills the compound shell path with even-odd winding so the hollow interior stays razor-sharp.
public struct BootstrapControllerIconView: View {
    public let size: CGFloat

    public init(size: CGFloat = BootstrapControllerIconGeometry.lockedHeaderIconSize) {
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / BootstrapControllerIconGeometry.viewBoxSize
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.translateBy(x: dx, y: dy)
            context.scaleBy(x: scale, y: scale)

            context.fill(
                BootstrapControllerIconGeometry.shellPath,
                with: .foreground,
                style: FillStyle(eoFill: true, antialiased: true)
            )
            context.fill(
                BootstrapControllerIconGeometry.controlsPath,
                with: .foreground,
                style: FillStyle(eoFill: false, antialiased: true)
            )
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
