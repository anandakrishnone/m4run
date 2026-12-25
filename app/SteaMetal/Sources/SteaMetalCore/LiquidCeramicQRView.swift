import SwiftUI

/// Canonical 25x25 Liquid Ceramic Steam QR matrix and validation helpers.
public enum LiquidCeramicQRMatrix {
    public static let dimension = 25

    public static let canonicalRows: [String] = [
        "0000000010110100100000000",
        "0000000001001101000000000",
        "0000000011010011100000000",
        "0000000000111010000000000",
        "0000000010101101100000000",
        "0000000001100100100000000",
        "0000000010101010100000000",
        "0000000001010011000000000",
        "1011011011001010110101101",
        "0100101100000000101100110",
        "1101100100000000011010011",
        "0011011000000000110011010",
        "1010110100000000010100101",
        "0110011000000000101110110",
        "1001101100000000011001011",
        "0110100100000000110110100",
        "1101011010110101001011011",
        "0000000011001011101100101",
        "0000000001101100010110110",
        "0000000010010110111001001",
        "0000000011101001010110110",
        "0000000000110110101101011",
        "0000000011010011010011100",
        "0000000001001100101100101",
        "0000000010110111011011010"
    ]

    public static let canonicalGrid: [[Bool]] = canonicalRows.map { row in
        row.map { $0 == "1" }
    }

    /// Returns true if `(row, col)` is an active data module outside the 3 finder eyes
    /// and outside the 7x7 centered official Valve Steam badge reserve.
    public static func isDataCell(row: Int, col: Int, grid: [[Bool]] = canonicalGrid) -> Bool {
        let n = grid.count
        guard row >= 0, col >= 0, row < n, col < grid[row].count else { return false }
        let inTL = row < 8 && col < 8
        let inTR = row < 8 && col >= n - 8
        let inBL = row >= n - 8 && col < 8
        let centerStart = (n - 7) / 2
        let centerEnd = centerStart + 6
        let inCenter = row >= centerStart && row <= centerEnd && col >= centerStart && col <= centerEnd
        if inTL || inTR || inBL || inCenter {
            return false
        }
        return grid[row][col]
    }
}

/// Locked Liquid Ceramic Steam QR renderer:
/// Matte ceramic (#eef0f4) rounded square (rx=30), fused connected rounded-pill modules,
/// squircle finder eyes, and exact official Valve Steam circular badge centered cleanly.
public struct LiquidCeramicQRView: View {
    @Environment(\.steametalTheme) private var theme

    public let size: CGFloat
    public let grid: [[Bool]]
    public let showCaption: Bool
    public let onTap: (() -> Void)?

    public init(
        size: CGFloat = 176,
        grid: [[Bool]] = LiquidCeramicQRMatrix.canonicalGrid,
        showCaption: Bool = true,
        onTap: (() -> Void)? = nil
    ) {
        self.size = size
        self.grid = grid
        self.showCaption = showCaption
        self.onTap = onTap
    }

    public var body: some View {
        VStack(spacing: 12) {
            qrTile
            if showCaption {
                Text("Scan with Steam app")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.mutedInk.opacity(0.85))
            }
        }
    }

    @ViewBuilder
    private var qrTile: some View {
        if let onTap {
            Button(action: onTap) {
                qrCanvas
            }
            .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.975))
            .accessibilityLabel("Scan with Steam app")
        } else {
            qrCanvas
        }
    }

    private var qrCanvas: some View {
        Canvas { context, canvasSize in
            let n = grid.count
            let cell: CGFloat = 10
            let pad: CGFloat = 20
            let total: CGFloat = CGFloat(n) * cell + pad * 2 // 290
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / total
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.translateBy(x: dx, y: dy)
            context.scaleBy(x: scale, y: scale)

            let ceramicBg = Color(hex: 0xEEF0F4)
            let fgInk = Color(hex: 0x101217)
            let borderStroke = Color(hex: 0x101217).opacity(0.10)

            // 1. Matte ceramic rounded container
            let outerRect = CGRect(x: 1, y: 1, width: total - 2, height: total - 2)
            let outerPath = Path(roundedRect: outerRect, cornerRadius: 30)
            context.fill(outerPath, with: .color(ceramicBg))
            context.stroke(outerPath, with: .color(borderStroke), lineWidth: 1.5)

            // 2. Fused connected rounded-pill data modules
            let inset: CGFloat = 0.85
            let modW: CGFloat = cell - inset * 2 // 8.3
            let pillR: CGFloat = 4.15
            var modulesPath = Path()

            for r in 0..<n {
                for c in 0..<n {
                    guard LiquidCeramicQRMatrix.isDataCell(row: r, col: c, grid: grid) else { continue }
                    let x = pad + CGFloat(c) * cell + inset
                    let y = pad + CGFloat(r) * cell + inset
                    modulesPath.addRoundedRect(
                        in: CGRect(x: x, y: y, width: modW, height: modW),
                        cornerSize: CGSize(width: pillR, height: pillR)
                    )
                    if LiquidCeramicQRMatrix.isDataCell(row: r, col: c + 1, grid: grid) {
                        modulesPath.addRect(CGRect(x: x + modW * 0.5, y: y, width: cell, height: modW))
                    }
                    if LiquidCeramicQRMatrix.isDataCell(row: r + 1, col: c, grid: grid) {
                        modulesPath.addRect(CGRect(x: x, y: y + modW * 0.5, width: modW, height: cell))
                    }
                }
            }
            context.fill(modulesPath, with: .color(fgInk))

            // 3. Three squircle finder eyes (7x7 cells = 70x70)
            let eyeCoords: [(Int, Int)] = [(0, 0), (n - 7, 0), (0, n - 7)]
            for (ec, er) in eyeCoords {
                let ox = pad + CGFloat(ec) * cell
                let oy = pad + CGFloat(er) * cell
                let outerEye = Path(
                    roundedRect: CGRect(x: ox + 5, y: oy + 5, width: 60, height: 60),
                    cornerRadius: 18
                )
                context.stroke(outerEye, with: .color(fgInk), lineWidth: 10)
                let innerEye = Path(
                    roundedRect: CGRect(x: ox + 20, y: oy + 20, width: 30, height: 30),
                    cornerRadius: 9
                )
                context.fill(innerEye, with: .color(fgInk))
            }

            // 4. Centered Official Valve Steam circular badge (exact 7-stop gradient + white piston)
            let center = total * 0.5 // 145
            let badgeRadius: CGFloat = 30.5
            let quietRadius = badgeRadius + 5.5
            let quietCircle = Path(
                ellipseIn: CGRect(
                    x: center - quietRadius,
                    y: center - quietRadius,
                    width: quietRadius * 2,
                    height: quietRadius * 2
                )
            )
            context.fill(quietCircle, with: .color(ceramicBg))

            let badgeScale = (badgeRadius * 2) / 64.0
            var badgeCtx = context
            badgeCtx.translateBy(x: center - badgeRadius, y: center - badgeRadius)
            badgeCtx.scaleBy(x: badgeScale, y: badgeScale)

            let officialGradient = Gradient(stops: [
                .init(color: Color(hex: 0x111D2E), location: 0.0),
                .init(color: Color(hex: 0x051839), location: 0.212),
                .init(color: Color(hex: 0x0A1B48), location: 0.407),
                .init(color: Color(hex: 0x132E62), location: 0.581),
                .init(color: Color(hex: 0x144B7E), location: 0.738),
                .init(color: Color(hex: 0x136497), location: 0.873),
                .init(color: Color(hex: 0x1387B8), location: 1.0)
            ])

            badgeCtx.fill(
                OfficialSteamLogoGeometry.discPath,
                with: .linearGradient(
                    officialGradient,
                    startPoint: CGPoint(x: 32, y: 0),
                    endPoint: CGPoint(x: 32, y: 64)
                )
            )
            badgeCtx.fill(OfficialSteamLogoGeometry.armPath, with: .color(.white))
        }
        .frame(width: size, height: size)
    }
}

/// Exact official Valve Steam logo paths (64x64 coordinate space) parsed via full SVG path math.
public enum OfficialSteamLogoGeometry {
    public static let discSVGPath =
        "M1.305 41.202C5.259 54.386 17.488 64 31.959 64c17.673 0 32-14.327 32-32s-14.327-32-32-32C15.001 0 1.124 13.193.028 29.874c2.074 3.477 2.879 5.628 1.275 11.328z"

    public static let armSVGPath =
        "M30.31 23.985l.003.158-7.83 11.375c-1.268-.058-2.54.165-3.748.662a8.14 8.14 0 0 0-1.498.8L.042 29.893s-.398 6.546 1.26 11.424l12.156 5.016c.6 2.728 2.48 5.12 5.242 6.27a8.88 8.88 0 0 0 11.603-4.782 8.89 8.89 0 0 0 .684-3.656L42.18 36.16l.275.005c6.705 0 12.155-5.466 12.155-12.18s-5.44-12.16-12.155-12.174c-6.702 0-12.155 5.46-12.155 12.174zm-1.88 23.05c-1.454 3.5-5.466 5.147-8.953 3.694a6.84 6.84 0 0 1-3.524-3.362l3.957 1.64a5.04 5.04 0 0 0 6.591-2.719 5.05 5.05 0 0 0-2.715-6.601l-4.1-1.695c1.578-.6 3.372-.62 5.05.077 1.7.703 3 2.027 3.696 3.72s.692 3.56-.01 5.246M42.466 32.1a8.12 8.12 0 0 1-8.098-8.113 8.12 8.12 0 0 1 8.098-8.111 8.12 8.12 0 0 1 8.1 8.111 8.12 8.12 0 0 1-8.1 8.113m-6.068-8.126a6.09 6.09 0 0 1 6.08-6.095c3.355 0 6.084 2.73 6.084 6.095a6.09 6.09 0 0 1-6.084 6.093 6.09 6.09 0 0 1-6.081-6.093z"

    public static let discPath: Path = SVGPathParser.parse(discSVGPath)
    public static let armPath: Path = SVGPathParser.parse(armSVGPath)
}

/// Complete W3C SVG path parser supporting M/m, L/l, H/h, V/v, C/c, S/s, Q/q, A/a, Z/z.
public enum SVGPathParser {
    public static func parse(_ d: String) -> Path {
        var path = Path()
        let chars = Array(d.utf8)
        var idx = 0
        let count = chars.count

        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var currentCommand: UInt8 = 0

        func skipSeparators() {
            while idx < count {
                let c = chars[idx]
                if c == 32 || c == 9 || c == 10 || c == 13 || c == 44 { // space, tab, nl, cr, comma
                    idx += 1
                } else {
                    break
                }
            }
        }

        func isLetter(_ c: UInt8) -> Bool {
            (c >= 65 && c <= 90) || (c >= 97 && c <= 122)
        }

        func readFlag() -> Bool? {
            skipSeparators()
            guard idx < count else { return nil }
            let c = chars[idx]
            if c == 48 { idx += 1; return false }
            if c == 49 { idx += 1; return true }
            return nil
        }

        func readNumber() -> CGFloat? {
            skipSeparators()
            guard idx < count else { return nil }
            let start = idx
            if chars[idx] == 43 || chars[idx] == 45 { // + or -
                idx += 1
            }
            var hasDigits = false
            while idx < count && chars[idx] >= 48 && chars[idx] <= 57 {
                hasDigits = true
                idx += 1
            }
            if idx < count && chars[idx] == 46 { // .
                idx += 1
                while idx < count && chars[idx] >= 48 && chars[idx] <= 57 {
                    hasDigits = true
                    idx += 1
                }
            }
            if !hasDigits {
                idx = start
                return nil
            }
            if idx < count && (chars[idx] == 101 || chars[idx] == 69) { // e or E
                let expStart = idx
                idx += 1
                if idx < count && (chars[idx] == 43 || chars[idx] == 45) {
                    idx += 1
                }
                var expDigits = false
                while idx < count && chars[idx] >= 48 && chars[idx] <= 57 {
                    expDigits = true
                    idx += 1
                }
                if !expDigits {
                    idx = expStart
                }
            }
            let slice = String(decoding: chars[start..<idx], as: UTF8.self)
            guard let val = Double(slice) else { return nil }
            return CGFloat(val)
        }

        while true {
            skipSeparators()
            if idx >= count { break }

            let peek = chars[idx]
            if isLetter(peek) {
                currentCommand = peek
                idx += 1
            }

            switch currentCommand {
            case 77, 109: // M, m
                guard let x = readNumber(), let y = readNumber() else { return path }
                let target = currentCommand == 109
                    ? CGPoint(x: current.x + x, y: current.y + y)
                    : CGPoint(x: x, y: y)
                path.move(to: target)
                current = target
                subpathStart = target
                lastCubicControl = nil
                // Subsequent coordinate pairs default to L or l
                currentCommand = (currentCommand == 109) ? 108 : 76

            case 76, 108: // L, l
                guard let x = readNumber(), let y = readNumber() else { return path }
                let target = currentCommand == 108
                    ? CGPoint(x: current.x + x, y: current.y + y)
                    : CGPoint(x: x, y: y)
                path.addLine(to: target)
                current = target
                lastCubicControl = nil

            case 72, 104: // H, h
                guard let x = readNumber() else { return path }
                let target = CGPoint(x: currentCommand == 104 ? current.x + x : x, y: current.y)
                path.addLine(to: target)
                current = target
                lastCubicControl = nil

            case 86, 118: // V, v
                guard let y = readNumber() else { return path }
                let target = CGPoint(x: current.x, y: currentCommand == 118 ? current.y + y : y)
                path.addLine(to: target)
                current = target
                lastCubicControl = nil

            case 67, 99: // C, c
                guard
                    let x1 = readNumber(), let y1 = readNumber(),
                    let x2 = readNumber(), let y2 = readNumber(),
                    let x = readNumber(), let y = readNumber()
                else { return path }
                let isRel = currentCommand == 99
                let c1 = isRel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = isRel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = isRel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastCubicControl = c2

            case 83, 115: // S, s
                guard
                    let x2 = readNumber(), let y2 = readNumber(),
                    let x = readNumber(), let y = readNumber()
                else { return path }
                let isRel = currentCommand == 115
                let c1: CGPoint
                if let prev = lastCubicControl {
                    c1 = CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                } else {
                    c1 = current
                }
                let c2 = isRel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = isRel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addCurve(to: end, control1: c1, control2: c2)
                current = end
                lastCubicControl = c2

            case 81, 113: // Q, q
                guard
                    let x1 = readNumber(), let y1 = readNumber(),
                    let x = readNumber(), let y = readNumber()
                else { return path }
                let isRel = currentCommand == 113
                let c1 = isRel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let end = isRel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                path.addQuadCurve(to: end, control: c1)
                current = end
                lastCubicControl = nil

            case 65, 97: // A, a
                guard
                    let rxIn = readNumber(), let ryIn = readNumber(),
                    let xRotDeg = readNumber(),
                    let largeArc = readFlag(), let sweep = readFlag(),
                    let x = readNumber(), let y = readNumber()
                else { return path }
                let isRel = currentCommand == 97
                let end = isRel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                addSVGArc(
                    to: &path,
                    from: current,
                    to: end,
                    rx: abs(rxIn),
                    ry: abs(ryIn),
                    xAxisRotationDegrees: xRotDeg,
                    largeArc: largeArc,
                    sweep: sweep
                )
                current = end
                lastCubicControl = nil

            case 90, 122: // Z, z
                path.closeSubpath()
                current = subpathStart
                lastCubicControl = nil
                currentCommand = 0

            default:
                return path
            }
        }

        return path
    }

    /// W3C SVG 1.1 Appendix F.6.5/F.6.6 exact endpoint-to-center elliptical arc conversion
    /// decomposed into cubic Bezier segments.
    private static func addSVGArc(
        to path: inout Path,
        from p1: CGPoint,
        to p2: CGPoint,
        rx rxIn: CGFloat,
        ry ryIn: CGFloat,
        xAxisRotationDegrees: CGFloat,
        largeArc: Bool,
        sweep: Bool
    ) {
        if p1 == p2 { return }
        if rxIn == 0 || ryIn == 0 {
            path.addLine(to: p2)
            return
        }

        let phi = Double(xAxisRotationDegrees) * .pi / 180.0
        let cosPhi = cos(phi)
        let sinPhi = sin(phi)

        let dx2 = Double(p1.x - p2.x) * 0.5
        let dy2 = Double(p1.y - p2.y) * 0.5

        let x1p = cosPhi * dx2 + sinPhi * dy2
        let y1p = -sinPhi * dx2 + cosPhi * dy2

        var rx = Double(rxIn)
        var ry = Double(ryIn)

        let x1pSq = x1p * x1p
        let y1pSq = y1p * y1p
        let lambda = x1pSq / (rx * rx) + y1pSq / (ry * ry)
        if lambda > 1.0 {
            let root = sqrt(lambda)
            rx *= root
            ry *= root
        }

        let rxSq = rx * rx
        let rySq = ry * ry
        let num = max(0.0, rxSq * rySq - rxSq * y1pSq - rySq * x1pSq)
        let den = rxSq * y1pSq + rySq * x1pSq
        let coef = (largeArc == sweep ? -1.0 : 1.0) * sqrt(den == 0 ? 0 : num / den)

        let cxp = coef * (rx * y1p / ry)
        let cyp = coef * (-ry * x1p / rx)

        let midX = Double(p1.x + p2.x) * 0.5
        let midY = Double(p1.y + p2.y) * 0.5
        let cx = cosPhi * cxp - sinPhi * cyp + midX
        let cy = sinPhi * cxp + cosPhi * cyp + midY

        func vectorAngle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let mag = sqrt((ux * ux + uy * uy) * (vx * vx + vy * vy))
            let cosVal = max(-1.0, min(1.0, mag == 0 ? 1.0 : dot / mag))
            let sign = (ux * vy - uy * vx) < 0 ? -1.0 : 1.0
            return sign * acos(cosVal)
        }

        let ux = (x1p - cxp) / rx
        let uy = (y1p - cyp) / ry
        let vx = (-x1p - cxp) / rx
        let vy = (-y1p - cyp) / ry

        let theta1 = vectorAngle(1.0, 0.0, ux, uy)
        var dTheta = vectorAngle(ux, uy, vx, vy)

        if !sweep && dTheta > 0 {
            dTheta -= 2.0 * .pi
        } else if sweep && dTheta < 0 {
            dTheta += 2.0 * .pi
        }

        let segments = max(1, Int(ceil(abs(dTheta) / (.pi * 0.5))))
        let delta = dTheta / Double(segments)
        let t = (4.0 / 3.0) * tan(delta * 0.25)

        func mapPoint(_ x: Double, _ y: Double) -> CGPoint {
            let px = cosPhi * rx * x - sinPhi * ry * y + cx
            let py = sinPhi * rx * x + cosPhi * ry * y + cy
            return CGPoint(x: px, y: py)
        }

        var angle = theta1
        for _ in 0..<segments {
            let nextAngle = angle + delta
            let cos1 = cos(angle)
            let sin1 = sin(angle)
            let cos2 = cos(nextAngle)
            let sin2 = sin(nextAngle)

            let c1 = mapPoint(cos1 - t * sin1, sin1 + t * cos1)
            let c2 = mapPoint(cos2 + t * sin2, sin2 - t * cos2)
            let end = mapPoint(cos2, sin2)
            path.addCurve(to: end, control1: c1, control2: c2)
            angle = nextAngle
        }
    }
}
