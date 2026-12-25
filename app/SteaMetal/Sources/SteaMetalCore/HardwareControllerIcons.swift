import SwiftUI

// MARK: - 6 Authentic MIT Hardware Controller Vectors (AL2009man/Gamepad-Asset-Pack)

public enum HardwareControllerKind: String, Sendable, Equatable, CaseIterable, Identifiable {
    case xbox
    case dualsense
    case ds4
    case switchPro
    case joycon
    case generic

    public var id: String { rawValue }

    /// Consumer-clean display name (zero protocol or slot jargon).
    public var displayName: String {
        switch self {
        case .xbox: return "Xbox Wireless"
        case .dualsense: return "DualSense"
        case .ds4: return "DualShock 4"
        case .switchPro: return "Switch Pro"
        case .joycon: return "Switch Joy-Con"
        case .generic: return "Game Controller"
        }
    }

    /// Proportional optical sizing inside the 38x38 360-degree Ring Timer.
    public func ringIconSize(baseWidth: CGFloat = 23.0) -> CGSize {
        switch self {
        case .joycon:
            return CGSize(width: baseWidth * 0.84, height: baseWidth * 0.94)
        default:
            return CGSize(width: baseWidth, height: baseWidth * 0.72)
        }
    }
}

public enum ControllerConnectionType: String, Sendable, Equatable, CaseIterable {
    case bluetooth
    case usbC
}

/// Parameterized separator between battery readout and Bluetooth/USB-C symbol on Card 01.
public enum ControllerMetaSeparator: String, Sendable, Equatable, CaseIterable {
    case cleanBreath
    case hairlineTick
    case transportChip
    case microSlash
    case besideTitle
    case symbolFirst
}

public struct ControllerToastMetadata: Sendable, Equatable {
    public let controller: HardwareControllerKind
    /// Optional battery percentage (wireless Bluetooth only; always `nil` for wired USB-C).
    public let batteryPercent: Int?
    public let connection: ControllerConnectionType
    public let separator: ControllerMetaSeparator

    public init(
        controller: HardwareControllerKind,
        batteryPercent: Int? = nil,
        connection: ControllerConnectionType,
        separator: ControllerMetaSeparator = .besideTitle
    ) {
        self.controller = controller
        self.connection = connection
        self.separator = separator
        if connection == .usbC {
            self.batteryPercent = nil
        } else if let pct = batteryPercent {
            self.batteryPercent = max(0, min(100, pct))
        } else {
            self.batteryPercent = nil
        }
    }

    public var isWired: Bool {
        connection == .usbC
    }

    /// Low battery coral warning applies strictly to wireless Bluetooth controllers below 20%.
    public var isLowBattery: Bool {
        connection == .bluetooth && (batteryPercent ?? 100) < BatteryGlyphMath.lowBatteryThreshold
    }

    /// Consumer-clean controller title (never exposes XInput, HID, P1, or P2).
    public var displayTitle: String {
        controller.displayName
    }

    public var statusSubtitle: String {
        if connection == .bluetooth, let pct = batteryPercent {
            return "\(pct)%"
        }
        return "Connected"
    }
}

// MARK: - Pre-Parsed Vector Specs (Normalized to ViewBox Origin)

public struct HardwareControllerVectorSpec: Sendable {
    public let viewBoxSize: CGSize
    public let fillPaths: [Path]
    public let cutoutPaths: [Path]

    public var fillBoundingRect: CGRect {
        fillPaths.reduce(CGRect.null) { $0.union($1.boundingRect) }
    }

    public var cutoutBoundingRect: CGRect {
        cutoutPaths.reduce(CGRect.null) { $0.union($1.boundingRect) }
    }
}

public enum HardwareControllerGeometry {
    public static func spec(for kind: HardwareControllerKind) -> HardwareControllerVectorSpec {
        switch kind {
        case .xbox: return xboxSpec
        case .dualsense: return dualsenseSpec
        case .ds4: return ds4Spec
        case .switchPro: return switchProSpec
        case .joycon: return joyconSpec
        case .generic: return genericSpec
        }
    }

    private static func circlePath(cx: CGFloat, cy: CGFloat, r: CGFloat, transform: CGAffineTransform) -> Path {
        Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)).applying(transform)
    }

    private static func roundedRectPath(
        x: CGFloat,
        y: CGFloat,
        width: CGFloat,
        height: CGFloat,
        rx: CGFloat,
        ry: CGFloat? = nil,
        transform: CGAffineTransform
    ) -> Path {
        let size = CGSize(width: rx, height: ry ?? rx)
        return Path(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerSize: size)
            .applying(transform)
    }

    private static func svgPath(_ d: String, transform: CGAffineTransform) -> Path {
        SVGPathParser.parse(d).applying(transform)
    }

    // 01: Xbox Series X/S (`0 0 112.45 76.66`)
    private static let xboxSpec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(translationX: -82.63, y: -166.69)
        let shellLocal = CGAffineTransform(a: 0.26, b: 0, c: 0, d: 0.26, tx: 81.84, ty: 166.28)
        let dpadLocal = CGAffineTransform(a: 0.26, b: 0, c: 0, d: 0.26, tx: 82.63, ty: 166.69)

        let shell = svgPath(
            "M 137.05,1.54 68.95,25.30 67.36,34.15 C 67.14,33.88 50.37,53.23 43.23,69.70 34.48,89.87 14.09,150.91 7.68,185.11 c -9.05,48.33 -5.57,68.26 15.42,88.23 8.94,8.51 20.32,17.94 20.32,17.94 0,0 83.91,-73.96 84.68,-74.09 11.69,-1.96 163.09,-1.96 174.78,0 0.77,0.13 84.68,74.09 84.68,74.09 0,0 11.37,-9.43 20.32,-17.94 20.99,-19.97 24.47,-39.89 15.42,-88.23 C 416.91,150.91 396.51,89.87 387.77,69.70 380.63,53.23 363.86,33.88 363.64,34.15 L 362.05,25.30 293.95,1.54 272.36,17.99 H 158.64 Z",
            transform: shellLocal.concatenating(group)
        )

        let cutouts: [Path] = [
            circlePath(cx: 167.24, cy: 181.95, r: 4.06, transform: group),
            circlePath(cx: 174.83, cy: 189.53, r: 4.06, transform: group),
            circlePath(cx: 167.29, cy: 197.25, r: 4.06, transform: group),
            circlePath(cx: 159.84, cy: 189.60, r: 4.06, transform: group),
            circlePath(cx: 109.60, cy: 189.58, r: 7.01, transform: group),
            svgPath(
                "m 143.90,121.18 c -0.72,0 -1.30,0.58 -1.30,1.30 v 20.11 h -20.11 c -0.72,0 -1.30,0.58 -1.30,1.30 v 21.43 c 0,0.72 0.58,1.30 1.30,1.30 h 20.11 v 20.11 c 0,0.72 0.58,1.30 1.30,1.30 h 21.43 c 0.72,0 1.30,-0.58 1.30,-1.30 V 166.65 h 20.11 c 0.72,0 1.30,-0.58 1.30,-1.30 v -21.43 c 0,-0.72 -0.58,-1.30 -1.30,-1.30 h -20.11 v -20.11 c 0,-0.72 -0.58,-1.30 -1.30,-1.30 z",
                transform: dpadLocal.concatenating(group)
            ),
            circlePath(cx: 152.93, cy: 206.26, r: 7.01, transform: group)
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 112.45, height: 76.66),
            fillPaths: [shell],
            cutoutPaths: cutouts
        )
    }()

    // 02: PlayStation 5 DualSense (`0 0 113.51 74.80`)
    private static let dualsenseSpec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(translationX: -70.48, y: -266.88)

        let shell = svgPath(
            "m 95.99,266.88 c -0.62,0.00 -1.30,0.04 -2.01,0.12 -1.40,0.15 -2.87,0.47 -4.15,0.88 -1.28,0.40 -2.38,0.88 -3.15,1.25 -0.76,0.37 -1.19,0.63 -1.45,0.86 -0.25,0.23 -0.34,0.43 -0.38,0.78 -0.03,0.35 -0.02,0.85 -0.06,1.20 -0.03,0.35 -0.11,0.55 -0.21,0.69 -0.09,0.13 -0.20,0.20 -0.49,0.37 -0.28,0.17 -0.74,0.44 -1.32,0.85 -0.57,0.40 -1.26,0.94 -2.22,2.91 -0.96,1.97 -2.19,5.38 -3.39,9.14 -1.20,3.76 -2.36,7.87 -3.28,11.57 -0.92,3.69 -1.60,6.97 -2.14,9.78 -0.53,2.80 -0.92,5.14 -1.09,7.30 -0.16,2.15 -0.10,4.13 0.04,6.71 0.15,2.57 0.40,5.75 0.80,8.07 0.40,2.31 0.94,3.75 1.44,4.93 0.49,1.17 0.93,2.08 1.34,2.93 0.41,0.84 0.79,1.62 1.51,2.30 0.71,0.67 1.75,1.23 2.62,1.24 0.86,0.01 1.56,-0.53 1.94,-1.01 0.38,-0.48 0.44,-0.89 0.55,-1.70 0.10,-0.80 0.24,-2.01 0.62,-3.92 0.38,-1.90 1.00,-4.52 2.06,-7.68 1.05,-3.16 2.55,-6.86 3.63,-9.41 1.07,-2.55 1.74,-3.95 2.44,-5.27 0.69,-1.31 1.42,-2.54 2.28,-3.85 0.85,-1.31 1.83,-2.70 2.64,-3.79 0.81,-1.09 1.45,-1.87 2.22,-2.70 0.77,-0.82 1.68,-1.67 2.61,-2.68 0.93,-1.00 1.90,-2.16 2.77,-3.30 0.87,-1.14 1.66,-2.28 2.20,-3.68 0.53,-1.39 0.83,-3.06 0.93,-4.37 0.10,-1.31 0.02,-2.28 -0.12,-3.54 -0.14,-1.26 -0.36,-2.81 -0.70,-4.87 -0.34,-2.05 -0.81,-4.61 -1.06,-6.08 -0.25,-1.47 -0.29,-1.86 -0.31,-2.05 -0.01,-0.19 -0.01,-0.19 -0.02,-0.26 -0.00,-0.07 -0.02,-0.21 -0.14,-0.28 -0.12,-0.07 -0.35,-0.06 -0.72,-0.05 -0.37,0.00 -0.88,0.02 -1.24,-0.11 -0.35,-0.13 -0.55,-0.41 -0.72,-0.81 -0.16,-0.39 -0.28,-0.91 -0.43,-1.28 -0.15,-0.37 -0.33,-0.59 -0.63,-0.76 -0.29,-0.17 -0.70,-0.29 -1.58,-0.36 -0.43,-0.03 -0.99,-0.05 -1.61,-0.04 z m 62.50,0 c -0.62,-0.00 -1.17,0.01 -1.61,0.04 -0.87,0.06 -1.28,0.19 -1.58,0.36 -0.29,0.17 -0.48,0.39 -0.63,0.76 -0.15,0.37 -0.27,0.88 -0.43,1.28 -0.16,0.39 -0.36,0.67 -0.71,0.81 -0.35,0.13 -0.87,0.11 -1.24,0.11 -0.37,-0.00 -0.60,-0.01 -0.72,0.05 -0.12,0.07 -0.14,0.21 -0.14,0.28 -0.00,0.07 -0.00,0.07 -0.02,0.26 -0.02,0.19 -0.05,0.58 -0.31,2.05 -0.25,1.47 -0.72,4.03 -1.06,6.08 -0.34,2.05 -0.55,3.60 -0.70,4.87 -0.14,1.26 -0.22,2.23 -0.12,3.54 0.10,1.31 0.39,2.97 0.93,4.37 0.53,1.39 1.32,2.53 2.20,3.68 0.87,1.14 1.84,2.30 2.77,3.30 0.93,1.00 1.84,1.86 2.61,2.68 0.77,0.82 1.41,1.61 2.22,2.70 0.81,1.09 1.79,2.48 2.64,3.79 0.85,1.31 1.58,2.53 2.28,3.85 0.69,1.31 1.36,2.71 2.44,5.27 1.07,2.55 2.57,6.25 3.63,9.41 1.06,3.16 1.68,5.77 2.06,7.68 0.38,1.90 0.52,3.11 0.62,3.92 0.10,0.80 0.17,1.22 0.55,1.70 0.38,0.48 1.07,1.02 1.94,1.01 0.86,-0.01 1.91,-0.57 2.62,-1.24 0.71,-0.67 1.09,-1.45 1.51,-2.30 0.41,-0.84 0.85,-1.75 1.34,-2.93 0.49,-1.17 1.04,-2.62 1.44,-4.93 0.40,-2.31 0.65,-5.49 0.80,-8.07 0.15,-2.57 0.21,-4.55 0.04,-6.71 -0.16,-2.15 -0.55,-4.49 -1.09,-7.30 -0.53,-2.80 -1.21,-6.08 -2.14,-9.78 -0.92,-3.69 -2.08,-7.81 -3.28,-11.57 -1.20,-3.76 -2.43,-7.17 -3.39,-9.14 -0.96,-1.97 -1.64,-2.51 -2.22,-2.91 -0.57,-0.40 -1.03,-0.67 -1.32,-0.85 -0.28,-0.17 -0.39,-0.24 -0.49,-0.37 -0.09,-0.13 -0.17,-0.34 -0.21,-0.69 -0.03,-0.35 -0.02,-0.85 -0.06,-1.20 -0.03,-0.35 -0.12,-0.55 -0.38,-0.78 -0.25,-0.23 -0.69,-0.49 -1.45,-0.86 -0.76,-0.37 -1.86,-0.85 -3.15,-1.25 -1.28,-0.40 -2.75,-0.72 -4.15,-0.88 -0.70,-0.07 -1.39,-0.11 -2.01,-0.12 z m -31.15,1.68 c -3.64,0 -11.42,0.16 -16.81,0.62 l -0.28,0.02 c -0.94,0.07 -2.36,0.18 -2.97,0.36 l -0.00,10e-4 v 10e-4 c -1.80,0.43 -2.34,1.62 -1.92,4.23 0.02,0.09 2.22,10.07 2.95,13.81 0.26,1.26 0.86,2.34 1.69,3.04 1.22,1.03 2.48,1.53 3.85,1.53 l 26.41,-0.01 c 2.37,0 3.32,-0.81 4.16,-1.52 0.91,-0.77 1.45,-2.00 1.65,-2.89 l 2.61,-12.25 c 0.04,-0.22 0.09,-0.44 0.14,-0.66 0.16,-0.73 0.33,-1.49 0.35,-2.46 0.03,-1.60 -0.57,-2.43 -2.01,-2.80 v -10e-4 c -0.63,-0.18 -2.04,-0.29 -2.98,-0.36 l -0.28,-0.02 v -0.00 c -4.93,-0.42 -12.22,-0.64 -16.56,-0.62 z m 19.71,20.54 c -0.00,-9.7e-4 -0.00,-3.7e-4 -0.01,0.00 -0.04,0.02 -0.10,0.20 -0.28,0.65 -0.17,0.45 -0.47,0.80 -0.85,1.40 -0.37,0.59 -0.83,1.06 -1.24,1.39 -0.40,0.32 -0.75,0.51 -1.26,0.74 -0.50,0.22 -1.17,0.49 -1.60,0.62 -0.42,0.13 -0.62,0.13 -5.17,0.13 -1.78,0 -4.50,-0.00 -7.12,-0.00 v -5.2e-4 c -0.53,2e-5 -0.99,-1.2e-4 -1.44,0 -0.27,-8e-5 -0.46,6e-5 -0.73,0 v 5.2e-4 c -0.07,3e-5 -0.14,0 -0.22,0 v -5.2e-4 c -3.47,7.9e-4 -6.97,0.00 -9.31,0.00 -4.55,0 -4.75,-1.8e-4 -5.17,-0.13 -0.42,-0.13 -1.09,-0.39 -1.60,-0.62 -0.50,-0.22 -0.85,-0.41 -1.26,-0.74 -0.40,-0.32 -0.86,-0.80 -1.24,-1.39 -0.37,-0.59 -0.67,-0.95 -0.85,-1.40 -0.17,-0.45 -0.24,-0.63 -0.28,-0.65 -0.04,-0.02 -0.05,0.10 -0.06,0.17 -0.00,0.06 -0.00,0.06 -0.02,0.40 v 5.3e-4 c -0.02,0.33 -0.06,1.01 -0.34,1.91 -0.28,0.89 -0.80,2.02 -1.78,3.40 -0.97,1.37 -2.39,3.00 -3.72,4.52 -1.32,1.52 -2.56,2.93 -3.84,4.57 -1.28,1.63 -2.60,3.48 -3.76,5.30 -1.16,1.81 -2.15,3.60 -3.16,5.79 -1.00,2.18 -2.02,4.77 -3.10,7.94 -1.07,3.17 -2.20,6.95 -3.08,9.95 -0.87,3.00 -1.50,5.23 -1.83,6.46 -0.32,1.23 -0.34,1.46 -0.24,1.67 0.10,0.20 0.33,0.38 0.71,0.42 0.37,0.04 0.89,-0.05 1.45,-0.35 0.55,-0.29 1.15,-0.79 1.82,-1.69 0.66,-0.90 1.40,-2.22 2.54,-4.65 1.14,-2.43 2.69,-5.98 3.77,-8.46 1.07,-2.48 1.67,-3.89 2.11,-4.83 0.44,-0.94 0.72,-1.40 1.25,-1.97 0.52,-0.56 1.30,-1.22 2.04,-1.75 0.73,-0.52 1.43,-0.91 1.86,-1.15 0.43,-0.23 1.15,-0.40 9.48,-0.40 4.24,0 10.65,0.00 17.00,0.00 v 5.3e-4 c 1.13,6e-5 1.91,-7e-5 3.04,0 v -0.00 c 5.75,-0.00 11.59,-0.00 15.45,-0.00 8.33,0 9.05,0.16 9.48,0.40 0.43,0.23 1.13,0.62 1.86,1.15 0.73,0.52 1.51,1.18 2.04,1.75 0.52,0.56 0.81,1.03 1.25,1.97 0.44,0.94 1.04,2.35 2.11,4.83 1.07,2.48 2.62,6.03 3.77,8.46 1.14,2.43 1.88,3.75 2.54,4.65 0.66,0.90 1.26,1.40 1.82,1.69 0.55,0.29 1.07,0.39 1.45,0.35 0.37,-0.04 0.60,-0.22 0.71,-0.42 0.10,-0.20 0.08,-0.44 -0.24,-1.67 -0.32,-1.23 -0.95,-3.46 -1.83,-6.46 -0.87,-3.00 -2.01,-6.77 -3.08,-9.95 -1.07,-3.17 -2.09,-5.76 -3.10,-7.94 -1.00,-2.18 -2.00,-3.97 -3.16,-5.79 -1.16,-1.81 -2.48,-3.66 -3.76,-5.30 -1.28,-1.63 -2.51,-3.04 -3.84,-4.57 -1.32,-1.52 -2.75,-3.15 -3.72,-4.52 -0.97,-1.37 -1.49,-2.50 -1.78,-3.40 -0.28,-0.89 -0.32,-1.57 -0.34,-1.91 v -5.3e-4 c -0.02,-0.33 -0.02,-0.33 -0.02,-0.40 -0.00,-0.05 -0.02,-0.16 -0.05,-0.17 z",
            transform: group
        )

        let cutouts: [Path] = [
            circlePath(cx: 162.66, cy: 295.27, r: 3.73, transform: group),
            circlePath(cx: 169.77, cy: 288.33, r: 3.73, transform: group),
            circlePath(cx: 162.71, cy: 280.85, r: 3.73, transform: group),
            circlePath(cx: 155.63, cy: 288.20, r: 3.73, transform: group),
            svgPath(
                "m 101.22,288.98 c 0,1.25 -0.20,2.31 -0.69,2.84 -0.44,0.47 -0.89,0.58 -1.40,0.53 -0.51,-0.05 -3.12,-0.26 -3.12,-0.26 0,0 -0.48,-0.09 -0.82,-0.38 -0.25,-0.22 -1.88,-1.83 -1.88,-1.83 0,0 -0.35,-0.33 -0.35,-0.89 0,-0.55 0.35,-0.89 0.35,-0.89 0,0 1.63,-1.61 1.88,-1.83 0.34,-0.29 0.82,-0.38 0.82,-0.38 0,0 2.61,-0.21 3.12,-0.26 0.51,-0.05 0.96,0.06 1.40,0.53 0.49,0.52 0.69,1.58 0.69,2.84",
                transform: group
            ),
            svgPath(
                "m 81.86,288.98 c 0,1.25 0.20,2.31 0.69,2.84 0.44,0.47 0.89,0.58 1.40,0.53 0.51,-0.05 3.12,-0.26 3.12,-0.26 0,0 0.48,-0.09 0.82,-0.38 0.25,-0.22 1.88,-1.83 1.88,-1.83 0,0 0.35,-0.33 0.35,-0.89 0,-0.55 -0.35,-0.89 -0.35,-0.89 0,0 -1.63,-1.61 -1.88,-1.83 -0.34,-0.29 -0.82,-0.38 -0.82,-0.38 0,0 -2.61,-0.21 -3.12,-0.26 -0.51,-0.05 -0.96,0.06 -1.40,0.53 -0.49,0.52 -0.69,1.58 -0.69,2.84",
                transform: group
            ),
            svgPath(
                "m 91.65,298.46 c -1.25,0 -2.31,-0.20 -2.84,-0.69 -0.47,-0.44 -0.58,-0.89 -0.53,-1.40 0.05,-0.51 0.26,-3.12 0.26,-3.12 0,0 0.09,-0.48 0.38,-0.82 0.22,-0.25 1.83,-1.88 1.83,-1.88 0,0 0.33,-0.35 0.89,-0.35 0.55,0 0.89,0.35 0.89,0.35 0,0 1.61,1.63 1.83,1.88 0.29,0.34 0.38,0.82 0.38,0.82 0,0 0.21,2.61 0.26,3.12 0.05,0.51 -0.06,0.96 -0.53,1.40 -0.52,0.49 -1.58,0.69 -2.84,0.69",
                transform: group
            ),
            svgPath(
                "m 91.59,279.19 c -1.25,0 -2.31,0.20 -2.84,0.69 -0.47,0.44 -0.58,0.89 -0.53,1.40 0.05,0.51 0.26,3.12 0.26,3.12 0,0 0.09,0.48 0.38,0.82 0.22,0.25 1.83,1.88 1.83,1.88 0,0 0.33,0.35 0.89,0.35 0.55,0 0.89,-0.35 0.89,-0.35 0,0 1.61,-1.63 1.83,-1.88 0.29,-0.34 0.38,-0.82 0.38,-0.82 0,0 0.21,-2.61 0.26,-3.12 0.05,-0.51 -0.06,-0.96 -0.53,-1.40 -0.52,-0.49 -1.58,-0.69 -2.84,-0.69",
                transform: group
            ),
            svgPath(
                "m 153.13,279.66 c 0.08,0.03 0.16,0.05 0.24,0.07 0.80,0.17 1.63,-0.25 1.92,-1.03 l 1.26,-2.79 c 0.15,-0.41 0.14,-0.87 -0.03,-1.28 -0.18,-0.41 -0.52,-0.73 -0.94,-0.89 -0.86,-0.33 -1.84,0.10 -2.18,0.96 l -1.26,2.78 c -0.15,0.41 -0.14,0.87 0.03,1.28 0.18,0.41 0.52,0.72 0.94,0.89",
                transform: group
            ),
            svgPath(
                "m 101.44,279.66 c -0.08,0.03 -0.16,0.05 -0.24,0.07 -0.80,0.17 -1.63,-0.25 -1.92,-1.03 l -1.26,-2.79 c -0.15,-0.41 -0.14,-0.87 0.03,-1.28 0.18,-0.41 0.52,-0.73 0.94,-0.89 0.86,-0.33 1.84,0.10 2.18,0.96 l 1.26,2.78 c 0.15,0.41 0.14,0.87 -0.03,1.28 -0.18,0.41 -0.52,0.72 -0.94,0.89",
                transform: group
            ),
            circlePath(cx: 109.85, cy: 306.01, r: 7.14, transform: group),
            circlePath(cx: 143.35, cy: 306.01, r: 7.14, transform: group)
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 113.51, height: 74.80),
            fillPaths: [shell],
            cutoutPaths: cutouts
        )
    }()

    // 03: PlayStation 4 DualShock 4 (`0 0 112.68 72.53`)
    private static let ds4Spec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(translationX: -26.84, y: -130.35)

        let shell = svgPath(
            "m 48.44,130.35 c -2.65,0.00 -5.20,1.07 -7.10,2.99 l -0.00,-0.00 c -0.54,0.54 -1.09,1.10 -1.76,2.11 -0.66,1.01 -1.44,2.47 -2.44,4.66 -0.99,2.18 -2.19,5.10 -3.13,7.74 -0.93,2.64 -1.60,5.01 -2.34,8.06 -0.74,3.05 -1.56,6.79 -2.25,10.36 -0.68,3.57 -1.23,6.98 -1.66,10.78 -0.43,3.79 -0.74,7.98 -1.05,12.17 l 0.00,5.3e-4 c -0.01,0.28 -0.02,0.56 -0.03,0.84 -3e-6,7.05 5.55,12.77 12.39,12.77 5.84,-5.3e-4 10.90,-4.21 12.12,-10.10 1.38,-4.83 2.76,-9.66 3.61,-12.32 0.42,-1.32 0.71,-2.11 0.93,-2.59 0.22,-0.47 0.37,-0.64 0.56,-0.77 0.09,-0.06 0.16,-0.11 0.38,-0.16 0.18,-0.04 0.49,-0.07 0.96,-0.10 1.87,1.96 4.43,3.06 7.09,3.06 2.75,-5.3e-4 5.39,-1.17 7.27,-3.25 6.91,-0.02 15.42,-0.03 22.01,-0.01 1.88,2.08 4.52,3.26 7.29,3.26 2.59,-0.00 5.08,-1.04 6.94,-2.91 0.27,0.04 0.47,0.10 0.64,0.15 0.78,0.26 1.13,0.61 1.62,1.62 0.48,1.01 1.08,2.66 1.86,5.02 0.78,2.35 1.75,5.42 2.73,8.49 l 0.00,-0.00 c 1.02,6.12 6.17,10.60 12.21,10.60 6.84,-1.2e-4 12.39,-5.72 12.39,-12.77 -0.00,-0.80 -0.07,-1.60 -0.22,-2.39 l 0.00,-5.3e-4 c -0.23,-2.90 -0.47,-5.82 -0.94,-9.36 -0.46,-3.54 -1.17,-7.70 -1.93,-11.66 -0.76,-3.95 -1.58,-7.69 -2.32,-10.75 -0.74,-3.05 -1.40,-5.42 -2.34,-8.06 -0.93,-2.64 -2.13,-5.55 -3.12,-7.74 -0.99,-2.18 -1.77,-3.65 -2.44,-4.66 -0.66,-1.01 -1.22,-1.57 -1.76,-2.11 l -0.01,0.01 c -1.89,-1.92 -4.45,-3.00 -7.11,-3.00 -3.26,0.00 -6.33,1.62 -8.23,4.35 H 56.68 c -1.90,-2.73 -4.97,-4.35 -8.24,-4.35 z",
            transform: group
        )

        let cutouts: [Path] = [
            circlePath(cx: 118.41, cy: 159.14, r: 3.88, transform: group),
            circlePath(cx: 126.45, cy: 151.24, r: 3.88, transform: group),
            circlePath(cx: 118.36, cy: 143.20, r: 3.88, transform: group),
            circlePath(cx: 110.22, cy: 151.17, r: 3.88, transform: group),
            circlePath(cx: 101.31, cy: 166.46, r: 6.61, transform: group),
            circlePath(cx: 64.94, cy: 166.46, r: 6.61, transform: group),
            roundedRectPath(x: 63.96, y: 136.85, width: 38.38, height: 18.31, rx: 1.73, transform: group),
            svgPath(
                "m 57.30,151.61 c 0,1.25 -0.20,2.31 -0.69,2.84 -0.44,0.47 -0.89,0.58 -1.40,0.53 -0.51,-0.05 -3.12,-0.26 -3.12,-0.26 0,0 -0.48,-0.09 -0.82,-0.38 -0.25,-0.22 -1.88,-1.83 -1.88,-1.83 0,0 -0.35,-0.33 -0.35,-0.89 0,-0.55 0.35,-0.89 0.35,-0.89 0,0 1.63,-1.61 1.88,-1.83 0.34,-0.29 0.82,-0.38 0.82,-0.38 0,0 2.61,-0.21 3.12,-0.26 0.51,-0.05 0.96,0.06 1.40,0.53 0.49,0.52 0.69,1.58 0.69,2.84",
                transform: group
            ),
            svgPath(
                "m 37.93,151.61 c 0,1.25 0.20,2.31 0.69,2.84 0.44,0.47 0.89,0.58 1.40,0.53 0.51,-0.05 3.12,-0.26 3.12,-0.26 0,0 0.48,-0.09 0.82,-0.38 0.25,-0.22 1.88,-1.83 1.88,-1.83 0,0 0.35,-0.33 0.35,-0.89 0,-0.55 -0.35,-0.89 -0.35,-0.89 0,0 -1.63,-1.61 -1.88,-1.83 -0.34,-0.29 -0.82,-0.38 -0.82,-0.38 0,0 -2.61,-0.21 -3.12,-0.26 -0.51,-0.05 -0.96,0.06 -1.40,0.53 -0.49,0.52 -0.69,1.58 -0.69,2.84",
                transform: group
            ),
            svgPath(
                "m 47.73,161.09 c -1.25,0 -2.31,-0.20 -2.84,-0.69 -0.47,-0.44 -0.58,-0.89 -0.53,-1.40 0.05,-0.51 0.26,-3.12 0.26,-3.12 0,0 0.09,-0.48 0.38,-0.82 0.22,-0.25 1.83,-1.88 1.83,-1.88 0,0 0.33,-0.35 0.89,-0.35 0.55,0 0.89,0.35 0.89,0.35 0,0 1.61,1.63 1.83,1.88 0.29,0.34 0.38,0.82 0.38,0.82 0,0 0.21,2.61 0.26,3.12 0.05,0.51 -0.06,0.96 -0.53,1.40 -0.52,0.49 -1.58,0.69 -2.84,0.69",
                transform: group
            ),
            svgPath(
                "m 47.66,141.82 c -1.25,0 -2.31,0.20 -2.84,0.69 -0.47,0.44 -0.58,0.89 -0.53,1.40 0.05,0.51 0.26,3.12 0.26,3.12 0,0 0.09,0.48 0.38,0.82 0.22,0.25 1.83,1.88 1.83,1.88 0,0 0.33,0.35 0.89,0.35 0.55,0 0.89,-0.35 0.89,-0.35 0,0 1.61,-1.63 1.83,-1.88 0.29,-0.34 0.38,-0.82 0.38,-0.82 0,0 0.21,-2.61 0.26,-3.12 0.05,-0.51 -0.06,-0.96 -0.53,-1.40 -0.52,-0.49 -1.58,-0.69 -2.84,-0.69",
                transform: group
            )
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 112.68, height: 72.53),
            fillPaths: [shell],
            cutoutPaths: cutouts
        )
    }()

    // 04: Nintendo Switch Pro (`0 0 112.59 77.74`)
    private static let switchProSpec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(translationX: -70.57, y: -159.61)
        let shellLocal = CGAffineTransform(a: 0.26, b: 0, c: 0, d: 0.26, tx: 70.10, ty: 159.37)

        let shell = svgPath(
            "m 126.35,0.88 c -2.23,-0.02 -4.80,0.08 -7.52,0.29 -3.63,0.28 -7.54,0.73 -11.88,1.55 -4.34,0.82 -9.11,2.00 -13.81,3.43 -4.69,1.43 -9.30,3.12 -12.92,4.59 -3.62,1.47 -6.26,2.75 -8.34,3.86 -2.08,1.10 -3.61,2.04 -5.69,3.45 -2.07,1.40 -4.70,3.28 -6.81,4.75 -2.10,1.47 -3.69,2.54 -4.78,3.48 -1.09,0.93 -1.65,1.72 -2.00,2.28 -0.17,0.28 -0.33,0.57 -0.43,0.98 -0.10,0.40 -0.15,0.92 -0.19,1.72 -0.07,1.60 -0.08,4.41 -0.28,5.78 -0.10,0.68 -0.24,0.98 -0.35,1.10 -0.10,0.11 -0.24,0.16 -0.57,0.23 -0.65,0.15 -1.66,0.34 -3.20,1.11 -1.54,0.77 -3.62,2.10 -4.99,3.14 -1.36,1.04 -2.03,1.85 -2.74,3.14 -0.70,1.29 -1.50,3.12 -3.52,9.52 -2.01,6.39 -5.26,17.36 -7.90,27.82 -2.64,10.45 -4.68,20.39 -6.79,32.14 -2.10,11.75 -4.26,25.34 -7.17,44.21 -2.90,18.86 -6.55,43.00 -8.83,58.00 -2.28,14.99 -3.19,20.86 -3.56,25.42 -0.36,4.56 -0.17,7.81 0.09,10.67 0.27,2.85 0.27,5.74 1.42,9.24 1.14,3.49 2.63,8.66 5.23,13.19 2.59,4.53 6.29,8.42 9.49,11.56 3.19,3.13 6.67,4.42 9.54,5.42 2.86,1.00 5.51,1.38 8.49,1.53 2.98,0.14 6.33,0.06 8.84,-0.07 2.51,-0.13 4.21,-0.32 6.07,-0.81 1.85,-0.49 3.84,-1.27 5.80,-2.30 1.95,-1.02 3.91,-2.31 6.40,-4.67 2.49,-2.35 5.54,-5.78 8.11,-9.38 2.56,-3.59 4.61,-7.33 8.15,-14.13 3.53,-6.80 8.55,-16.69 12.68,-24.39 4.13,-7.69 7.37,-13.21 9.66,-16.73 2.28,-3.52 3.60,-5.03 5.15,-6.48 1.54,-1.44 3.31,-2.80 5.18,-3.88 1.86,-1.08 3.84,-1.89 5.52,-2.31 0.83,-0.20 1.56,-0.32 6.15,-0.38 4.59,-0.06 13.00,-0.07 29.09,-0.08 7.61,-0.00 115.22,-0.00 122.84,0 16.08,0.00 24.49,0.01 29.09,0.08 4.59,0.06 5.31,0.17 6.15,0.38 1.67,0.41 3.66,1.23 5.52,2.31 1.86,1.08 3.63,2.43 5.18,3.88 1.54,1.44 2.86,2.95 5.15,6.48 2.28,3.52 5.53,9.03 9.66,16.73 4.13,7.69 9.15,17.59 12.68,24.39 3.53,6.80 5.58,10.54 8.15,14.13 2.56,3.59 5.61,7.02 8.11,9.38 2.49,2.35 4.45,3.64 6.40,4.67 1.95,1.02 3.94,1.81 5.80,2.30 1.85,0.49 3.56,0.68 6.07,0.81 2.51,0.13 5.85,0.22 8.84,0.07 2.98,-0.14 5.63,-0.53 8.49,-1.53 2.86,-1.00 6.34,-2.29 9.54,-5.42 3.19,-3.13 6.89,-7.02 9.49,-11.56 2.59,-4.53 4.08,-9.70 5.23,-13.19 1.14,-3.49 1.15,-6.38 1.42,-9.24 0.27,-2.85 0.46,-6.11 0.09,-10.67 -0.36,-4.56 -1.28,-10.42 -3.56,-25.42 -2.28,-14.99 -5.92,-39.13 -8.83,-58.00 -2.90,-18.86 -5.07,-32.45 -7.17,-44.21 -2.10,-11.75 -4.14,-21.69 -6.79,-32.14 -2.64,-10.45 -5.89,-21.42 -7.90,-27.82 -2.01,-6.39 -2.81,-8.23 -3.52,-9.52 -0.70,-1.29 -1.37,-2.10 -2.74,-3.14 -1.36,-1.04 -3.44,-2.37 -4.99,-3.14 -1.54,-0.77 -2.54,-0.96 -3.20,-1.11 -0.32,-0.07 -0.46,-0.11 -0.57,-0.23 -0.10,-0.11 -0.25,-0.41 -0.35,-1.10 -0.20,-1.37 -0.21,-4.18 -0.28,-5.78 -0.03,-0.80 -0.09,-1.31 -0.19,-1.72 -0.10,-0.40 -0.25,-0.70 -0.43,-0.98 -0.35,-0.56 -0.91,-1.35 -2.00,-2.28 -1.09,-0.93 -2.67,-2.00 -4.78,-3.48 -2.10,-1.47 -4.73,-3.35 -6.81,-4.75 -2.07,-1.40 -3.61,-2.35 -5.69,-3.45 -2.08,-1.10 -4.71,-2.38 -8.34,-3.86 C 345.29,9.29 340.68,7.61 335.98,6.17 331.29,4.74 326.51,3.55 322.17,2.73 317.83,1.91 313.92,1.46 310.29,1.17 307.56,0.96 304.99,0.85 302.76,0.88 v 0.00 c -0.74,0.01 -1.45,0.03 -2.11,0.07 -2.64,0.17 -4.56,0.62 -5.78,1.08 -1.22,0.46 -1.83,1.02 -2.24,1.72 -0.40,0.69 -0.68,1.50 -1.06,2.14 -0.37,0.64 -0.88,1.20 -1.41,1.59 -0.52,0.39 -1.07,0.62 -1.93,0.83 -0.42,0.10 -0.86,0.19 -4.24,0.28 -3.38,0.08 -9.65,0.14 -21.62,0.19 -5.90,0.02 -89.65,0.02 -95.55,0 -11.97,-0.04 -18.24,-0.10 -21.62,-0.19 -3.38,-0.08 -3.81,-0.17 -4.24,-0.28 -0.85,-0.21 -1.40,-0.44 -1.93,-0.83 -0.52,-0.39 -1.03,-0.94 -1.41,-1.59 -0.37,-0.64 -0.65,-1.45 -1.06,-2.14 -0.40,-0.69 -1.01,-1.25 -2.24,-1.72 -1.22,-0.46 -3.13,-0.91 -5.78,-1.08 -0.66,-0.04 -1.36,-0.06 -2.11,-0.07 z",
            transform: shellLocal.concatenating(group)
        )

        let cutouts: [Path] = [
            circlePath(cx: 147.89, cy: 183.68, r: 4.82, transform: group),
            circlePath(cx: 165.38, cy: 183.72, r: 4.82, transform: group),
            circlePath(cx: 156.61, cy: 191.53, r: 4.82, transform: group),
            circlePath(cx: 134.75, cy: 183.51, r: 3.63, transform: group),
            circlePath(cx: 141.54, cy: 198.86, r: 8.62, transform: group),
            roundedRectPath(x: 115.29, y: 180.48, width: 6.67, height: 6.14, rx: 0.56, transform: group),
            circlePath(cx: 112.62, cy: 174.95, r: 3.81, transform: group),
            circlePath(cx: 140.73, cy: 174.95, r: 3.81, transform: group),
            circlePath(cx: 156.61, cy: 175.88, r: 4.82, transform: group),
            svgPath(
                "m 107.20,190.51 c -0.18,0 -0.32,0.14 -0.32,0.32 v 5.03 h -5.04 c -0.18,0 -0.32,0.14 -0.32,0.32 v 5.37 c 0,0.18 0.14,0.32 0.32,0.32 h 5.04 v 5.03 c 0,0.18 0.14,0.32 0.32,0.32 h 5.37 c 0.18,0 0.32,-0.14 0.32,-0.32 v -5.03 h 5.03 c 0.18,0 0.32,-0.14 0.32,-0.32 v -5.37 c 0,-0.18 -0.14,-0.32 -0.32,-0.32 h -5.03 v -5.03 c 0,-0.18 -0.14,-0.32 -0.32,-0.32 z",
                transform: group
            ),
            circlePath(cx: 95.59, cy: 183.47, r: 8.62, transform: group)
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 112.59, height: 77.74),
            fillPaths: [shell],
            cutoutPaths: cutouts
        )
    }()

    // 05: Nintendo Switch Joy-Con Pair (`0 0 113.51 117.72`)
    private static let joyconSpec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(a: 2.88, b: 0, c: 0, d: 2.88, tx: -0.14, ty: -0.58)

        let rightShell = svgPath(
            "m 31.56,0.20 c 4.37,0 7.90,4.05 7.90,9.09 V 31.97 c 0,5.04 -3.52,9.09 -7.90,9.09 -0.07,0 -0.15,-10e-4 -0.22,-0.00 h -3.88 c -0.00,3e-5 -0.00,5.2e-4 -0.01,5.2e-4 h -2.65 c -0.62,0 -1.12,-0.50 -1.12,-1.12 v -0.85 h -0.09 c -0.69,0 -1.25,-0.55 -1.25,-1.25 V 3.43 c 0,-0.69 0.55,-1.25 1.25,-1.25 h 0.09 v -0.85 c 0,-0.62 0.50,-1.12 1.12,-1.12 h 1.63 1.02 3.91 c 0.06,-0.00 0.13,-0.00 0.20,-0.00 z",
            transform: group
        )

        let leftShell = svgPath(
            "m 7.95,0.20 c -4.37,0 -7.90,4.05 -7.90,9.09 V 31.97 c 0,5.04 3.52,9.09 7.90,9.09 0.07,0 0.15,-10e-4 0.22,-0.00 h 3.88 c 0.00,3e-5 0.00,5.2e-4 0.01,5.2e-4 h 2.65 c 0.62,0 1.12,-0.50 1.12,-1.12 v -0.85 h 0.09 c 0.69,0 1.25,-0.55 1.25,-1.25 V 3.43 c 0,-0.69 -0.55,-1.25 -1.25,-1.25 h -0.09 v -0.85 c 0,-0.62 -0.50,-1.12 -1.12,-1.12 H 13.09 12.07 8.15 c -0.06,-0.00 -0.13,-0.00 -0.20,-0.00 z",
            transform: group
        )

        let minusRotate = CGAffineTransform(rotationAngle: .pi / 2.0).concatenating(group)

        let cutouts: [Path] = [
            // Right Joy-Con cutouts
            circlePath(cx: 31.44, cy: 21.49, r: 2.86, transform: group),
            circlePath(cx: 27.56, cy: 29.80, r: 1.24, transform: group),
            circlePath(cx: 31.46, cy: 7.08, r: 1.54, transform: group),
            circlePath(cx: 34.21, cy: 9.82, r: 1.54, transform: group),
            circlePath(cx: 31.48, cy: 12.74, r: 1.54, transform: group),
            circlePath(cx: 28.66, cy: 9.83, r: 1.54, transform: group),
            svgPath(
                "m 27.33,2.13 c -0.09,0 -0.17,0.06 -0.17,0.15 v 1.08 h -1.08 c -0.08,0 -0.15,0.07 -0.15,0.17 v 0.69 c 0,0.09 0.06,0.17 0.15,0.17 h 1.08 v 1.08 c 0,0.08 0.07,0.14 0.17,0.14 h 0.69 c 0.09,0 0.17,-0.06 0.17,-0.14 V 4.41 h 1.08 c 0.08,0 0.15,-0.07 0.15,-0.17 V 3.53 c 0,-0.09 -0.06,-0.17 -0.15,-0.17 H 28.20 V 2.28 c 0,-0.08 -0.07,-0.15 -0.17,-0.15 z",
                transform: group
            ),
            // Left Joy-Con cutouts
            roundedRectPath(x: 10.59, y: 28.58, width: 2.46, height: 2.40, rx: 0.20, ry: 0.21, transform: group),
            circlePath(cx: 8.45, cy: 9.88, r: 2.86, transform: group),
            circlePath(cx: 8.12, cy: 18.60, r: 1.54, transform: group),
            circlePath(cx: 10.87, cy: 21.33, r: 1.54, transform: group),
            circlePath(cx: 8.14, cy: 24.25, r: 1.54, transform: group),
            circlePath(cx: 5.32, cy: 21.34, r: 1.54, transform: group),
            roundedRectPath(x: 3.42, y: -13.47, width: 1.01, height: 3.55, rx: 0.16, ry: 0.15, transform: minusRotate)
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 113.51, height: 117.72),
            fillPaths: [rightShell, leftShell],
            cutoutPaths: cutouts
        )
    }()

    // 06: Universal Game Controller (`0 0 111.84 71.89`)
    private static let genericSpec: HardwareControllerVectorSpec = {
        let group = CGAffineTransform(translationX: 2.05, y: -207.11)
        let shellLocal = CGAffineTransform(a: 0.26, b: 0, c: 0, d: 0.26, tx: -2.89, ty: 207.07)

        let shell = svgPath(
            "M 213.57,0.16 C 155.16,0.18 97.01,2.29 85.94,6.50 59.72,16.47 48.33,39.76 22.11,136.97 c -26.61,98.68 -25.63,120.10 6,131.22 28.67,10.08 52.36,-0.37 75.65,-33.41 l 21.46,-30.44 h 178.66 l 21.46,30.44 c 23.28,33.03 46.97,43.49 75.65,33.41 31.63,-11.12 32.61,-32.54 6,-131.22 C 380.78,39.76 369.39,16.47 343.17,6.50 332.10,2.29 273.95,0.18 215.54,0.16 c -0.65,-2.63e-4 -1.96,0 -1.96,0 z",
            transform: shellLocal.concatenating(group)
        )

        let cutouts: [Path] = [
            circlePath(cx: 76.05, cy: 223.55, r: 5.50, transform: group),
            circlePath(cx: 86.95, cy: 234.03, r: 5.50, transform: group),
            circlePath(cx: 75.84, cy: 245.21, r: 5.50, transform: group),
            circlePath(cx: 64.98, cy: 234.14, r: 5.50, transform: group),
            svgPath(
                "m 29.88,218.28 c -0.42,0 -0.78,0.36 -0.78,0.78 v 9.85 h -9.85 c -0.42,0 -0.78,0.35 -0.78,0.78 v 5.50 c 0,0.42 0.36,0.78 0.78,0.78 h 9.85 v 9.85 c 0,0.42 0.36,0.78 0.78,0.78 h 5.50 c 0.42,0 0.78,-0.36 0.78,-0.78 v -9.85 H 46.03 c 0.42,0 0.78,-0.36 0.78,-0.78 v -5.50 c 0,-0.42 -0.36,-0.78 -0.78,-0.78 h -9.85 v -9.85 c 0,-0.42 -0.35,-0.78 -0.78,-0.78 z",
                transform: group
            )
        ]

        return HardwareControllerVectorSpec(
            viewBoxSize: CGSize(width: 111.84, height: 71.89),
            fillPaths: [shell],
            cutoutPaths: cutouts
        )
    }()
}

// MARK: - Surface-Agnostic Vector Renderer (DestinationOut Transparent Cutouts)

/// Renders any of the 6 authentic MIT hardware controller silhouettes with transparent
/// `destinationOut` cutouts so it blends cleanly onto `#162A45`, hover `#1A3150`, or any surface.
public struct HardwareControllerIconView: View {
    public let kind: HardwareControllerKind
    public let size: CGSize
    public let color: Color?

    public init(kind: HardwareControllerKind, baseWidth: CGFloat = 23.0, color: Color? = nil) {
        self.kind = kind
        self.size = kind.ringIconSize(baseWidth: baseWidth)
        self.color = color
    }

    public init(kind: HardwareControllerKind, size: CGSize, color: Color? = nil) {
        self.kind = kind
        self.size = size
        self.color = color
    }

    public var body: some View {
        let spec = HardwareControllerGeometry.spec(for: kind)
        let shading: GraphicsContext.Shading = color.map { .color($0) } ?? .foreground

        Canvas { context, canvasSize in
            let scale = min(
                canvasSize.width / spec.viewBoxSize.width,
                canvasSize.height / spec.viewBoxSize.height
            )
            let dx = (canvasSize.width - spec.viewBoxSize.width * scale) * 0.5
            let dy = (canvasSize.height - spec.viewBoxSize.height * scale) * 0.5

            context.drawLayer { layer in
                layer.translateBy(x: dx, y: dy)
                layer.scaleBy(x: scale, y: scale)

                for fillPath in spec.fillPaths {
                    layer.fill(
                        fillPath,
                        with: shading,
                        style: FillStyle(eoFill: false, antialiased: true)
                    )
                }

                layer.blendMode = .destinationOut
                for cutPath in spec.cutoutPaths {
                    layer.fill(
                        cutPath,
                        with: .color(.black),
                        style: FillStyle(eoFill: true, antialiased: true)
                    )
                }
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityHidden(true)
    }
}

// MARK: - Polished Proportional Battery Icon (`26x13` -> `20x10.5pt`)

public enum BatteryGlyphMath {
    public static let viewBoxWidth: CGFloat = 26.0
    public static let viewBoxHeight: CGFloat = 13.0
    public static let renderSize = CGSize(width: 20.0, height: 10.5)
    public static let lowBatteryThreshold: Int = 20
    public static let minFillWidth: CGFloat = 1.8
    public static let maxFillWidth: CGFloat = 16.5

    /// Linearly maps clamped `4...100%` into `1.8...16.5` inside the `26x13` viewBox.
    public static func fillWidth(for percent: Int) -> CGFloat {
        let clamped = Double(max(4, min(100, percent)))
        let fraction = (clamped - 4.0) / 96.0
        return minFillWidth + CGFloat(fraction) * (maxFillWidth - minFillWidth)
    }

    public static func isLowBattery(percent: Int, isCharging: Bool) -> Bool {
        !isCharging && percent < lowBatteryThreshold
    }
}

public struct BatteryGlyphView: View {
    public let percent: Int
    public let isCharging: Bool
    public let forceLow: Bool
    public let knockoutColor: Color
    public let tintColor: Color

    private static let boltPath: Path = SVGPathParser.parse(
        "M12.1 2.2 L8.9 6.7 H11.3 L10.5 10.8 L13.8 6.2 H11.4 L12.1 2.2 Z"
    )

    public init(
        percent: Int,
        isCharging: Bool,
        knockoutColor: Color = SteamNavyPopupSpec.surfaceFill,
        tintColor: Color = .white
    ) {
        self.percent = percent
        self.isCharging = isCharging
        self.forceLow = false
        self.knockoutColor = knockoutColor
        self.tintColor = tintColor
    }

    public init(
        percent: Int,
        isLow: Bool,
        knockoutColor: Color = SteamNavyPopupSpec.surfaceFill,
        tintColor: Color = .white
    ) {
        self.percent = percent
        self.isCharging = false
        self.forceLow = isLow
        self.knockoutColor = knockoutColor
        self.tintColor = tintColor
    }

    public var body: some View {
        let low = forceLow || BatteryGlyphMath.isLowBattery(percent: percent, isCharging: isCharging)
        let fillW = BatteryGlyphMath.fillWidth(for: percent)

        Canvas { context, size in
            let sx = size.width / BatteryGlyphMath.viewBoxWidth
            let sy = size.height / BatteryGlyphMath.viewBoxHeight
            context.scaleBy(x: sx, y: sy)

            // Rounded outer battery shell
            let bodyRect = CGRect(x: 0.85, y: 1.15, width: 21.1, height: 10.7)
            context.stroke(
                Path(roundedRect: bodyRect, cornerRadius: 3.1),
                with: .color(tintColor.opacity(0.62)),
                lineWidth: 1.35
            )

            // Positive terminal cap
            let capRect = CGRect(x: 23.3, y: 4.35, width: 1.8, height: 4.3)
            context.fill(
                Path(roundedRect: capRect, cornerRadius: 0.9),
                with: .color(tintColor.opacity(0.56))
            )

            // Proportional inner charge bar
            let fillRect = CGRect(x: 3.15, y: 3.2, width: fillW, height: 6.6)
            let fillColor = low ? SteamNavyPopupSpec.warningAccent : tintColor.opacity(0.90)
            context.fill(
                Path(roundedRect: fillRect, cornerRadius: 1.45),
                with: .color(fillColor)
            )

            // Crisp charging bolt with Steam Navy knockout halo when connected via USB-C
            if isCharging {
                context.stroke(
                    Self.boltPath,
                    with: .color(knockoutColor),
                    style: StrokeStyle(lineWidth: 1.35, lineCap: .round, lineJoin: .round)
                )
                context.fill(
                    Self.boltPath,
                    with: .color(Color.white)
                )
            }
        }
        .frame(width: BatteryGlyphMath.renderSize.width, height: BatteryGlyphMath.renderSize.height)
        .accessibilityHidden(true)
    }
}

// MARK: - Polished Hardware Connection Symbols (Bluetooth Bind-Rune & USB-C Port Capsule)

public struct ConnectionSymbolView: View {
    public let connection: ControllerConnectionType
    public let scale: CGFloat
    public let strokeOpacity: Double?
    public let color: Color

    private static let bluetoothPath: Path = SVGPathParser.parse(
        "M4.2 5.9 L13.8 14.1 L9 18.2 V1.8 L13.8 5.9 L4.2 14.1"
    )

    public init(
        connection: ControllerConnectionType,
        scale: CGFloat = 1.0,
        strokeOpacity: Double? = nil,
        color: Color = .white
    ) {
        self.connection = connection
        self.scale = scale
        self.strokeOpacity = strokeOpacity
        self.color = color
    }

    public var body: some View {
        switch connection {
        case .bluetooth:
            let alpha = strokeOpacity ?? 0.84
            Canvas { context, size in
                let sx = size.width / 18.0
                let sy = size.height / 20.0
                context.scaleBy(x: sx, y: sy)

                context.stroke(
                    Self.bluetoothPath,
                    with: .color(color.opacity(alpha)),
                    style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round)
                )
            }
            .frame(width: 11.5 * scale, height: 13.0 * scale)
            .accessibilityLabel("Bluetooth")

        case .usbC:
            let outerAlpha = strokeOpacity ?? 0.80
            let innerAlpha = min(1.0, outerAlpha + 0.10)
            Canvas { context, size in
                let sx = size.width / 24.0
                let sy = size.height / 13.0
                context.scaleBy(x: sx, y: sy)

                context.stroke(
                    Path(roundedRect: CGRect(x: 1.0, y: 1.4, width: 22.0, height: 10.2), cornerRadius: 5.1),
                    with: .color(color.opacity(outerAlpha)),
                    lineWidth: 1.4
                )
                context.fill(
                    Path(roundedRect: CGRect(x: 6.2, y: 5.35, width: 11.6, height: 2.3), cornerRadius: 1.15),
                    with: .color(color.opacity(innerAlpha))
                )
            }
            .frame(width: 19.0 * scale, height: 10.5 * scale)
            .accessibilityLabel("USB-C")
        }
    }
}
