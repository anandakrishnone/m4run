import SwiftUI

// MARK: - Live Hardware Gamepad Tester & Configure Window (Pure Flat 2D SteaMetal Aesthetic)

/// Floating diagnostic tester modal opened from `Configure` in `ControllersSideDrawerView`.
/// Implements the functional depth of HardwareTester & WebCamMicTest (live button state,
/// analog L2/R2 gauges, dual thumbstick XY circularity error radars, true native polling Hz,
/// dual-motor CoreHaptics rumble test, deadzone & prompt tuning) dressed in pure flat 2D SteaMetal design.
public struct ControllerTesterWindowView: View {
    @Environment(\.steametalTheme) private var theme

    public let device: ConnectedControllerDevice
    public let diagnostics: LiveGamepadDiagnosticState
    public let onClose: () -> Void
    public let onResetCircularity: () -> Void
    public let onTestRumble: (_ left: Bool, _ right: Bool) -> Void
    public let onUpdateDeadzone: (Int) -> Void
    public let onUpdatePromptStyle: (ControllerPromptStyle) -> Void
    public let onToggleVibration: () -> Void

    public init(
        device: ConnectedControllerDevice,
        diagnostics: LiveGamepadDiagnosticState,
        onClose: @escaping () -> Void,
        onResetCircularity: @escaping () -> Void = {},
        onTestRumble: @escaping (_ left: Bool, _ right: Bool) -> Void = { _, _ in },
        onUpdateDeadzone: @escaping (Int) -> Void = { _ in },
        onUpdatePromptStyle: @escaping (ControllerPromptStyle) -> Void = { _ in },
        onToggleVibration: @escaping () -> Void = {}
    ) {
        self.device = device
        self.diagnostics = diagnostics
        self.onClose = onClose
        self.onResetCircularity = onResetCircularity
        self.onTestRumble = onTestRumble
        self.onUpdateDeadzone = onUpdateDeadzone
        self.onUpdatePromptStyle = onUpdatePromptStyle
        self.onToggleVibration = onToggleVibration
    }

    private var isDark: Bool { theme.isDark }
    private var ink: Color { ControllersDrawerSpec.primaryInk(isDark: isDark) }
    private var mutedInk: Color { ControllersDrawerSpec.mutedInk(isDark: isDark) }
    private var softBg: Color { ControllersDrawerSpec.softSurfaceFill(isDark: isDark) }
    private var accentBlue: Color { Color(hex: 0x1C72E2) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

        VStack(spacing: 0) {
            headerBar

            Rectangle()
                .fill(ControllersDrawerSpec.hairlineColor(isDark: isDark))
                .frame(height: 1)
                .padding(.horizontal, 26)
                .padding(.top, 16)

            HStack(alignment: .top, spacing: 20) {
                // Left Column: Analog Triggers + Live Button Matrix + Interactive Hardware Silhouette
                VStack(spacing: 14) {
                    triggersAndShouldersCard
                    liveButtonsSchematicCard
                }
                .frame(maxWidth: .infinity)

                // Right Column: Dual Stick Circularity Radars + Configuration & Rumble Test
                VStack(spacing: 14) {
                    dualStickCircularityCard
                    tuningAndRumbleCard
                }
                .frame(width: 316)
            }
            .padding(24)
        }
        .frame(width: 740)
        .background(shape.fill(ControllersDrawerSpec.surfaceFill(isDark: isDark)))
        .overlay(shape.strokeBorder(ControllersDrawerSpec.borderStroke(isDark: isDark), lineWidth: 1))
        .clipShape(shape)
    }

    // MARK: - Header (Locked Bare X + Beside Title Connection Symbol + Live Polling Rate)

    private var headerBar: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(softBg)
                    .frame(width: 40, height: 40)
                HardwareControllerIconView(kind: device.kind, baseWidth: 23, color: ink)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 7) {
                    Text(device.name)
                        .font(.system(size: 16.5, weight: .semibold))
                        .tracking(-0.35)
                        .foregroundStyle(ink)
                    ConnectionSymbolView(connection: device.connection, scale: 0.88, strokeOpacity: 0.72, color: ink)
                }

                HStack(spacing: 10) {
                    if device.connection == .usbC {
                        Text("Connected")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(mutedInk)
                    } else if let pct = device.batteryPercent {
                        HStack(spacing: 5) {
                            BatteryGlyphView(percent: pct, isLow: pct < 20, tintColor: pct < 20 ? Color(hex: 0xF26D78) : ink)
                            Text("\(pct)%")
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(mutedInk)
                        }
                    }

                    if diagnostics.pollingRateHz > 0 {
                        Text("\(Int(diagnostics.pollingRateHz.rounded())) Hz  \(String(format: "%.1f ms", diagnostics.pollingIntervalMs))")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(mutedInk)
                    }
                }
            }

            Spacer(minLength: 12)

            Text(diagnostics.lastInputLabel)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(mutedInk)
                .padding(.horizontal, 12)
                .frame(height: 28)
                .background(Capsule().fill(softBg))

            Button(action: onClose) {
                TesterBareCloseGlyph()
                    .stroke(ink, style: StrokeStyle(lineWidth: 1.85, lineCap: .round))
                    .frame(width: 13, height: 13)
                    .opacity(0.62)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close Controller Tester")
        }
        .padding(.top, 22)
        .padding(.horizontal, 26)
    }

    // MARK: - Analog Triggers (L2/LT & R2/RT) + Bumpers

    private var triggersAndShouldersCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                analogTriggerMeter(
                    label: device.effectivePromptStyle == .playstation ? "L2" : "LT",
                    value: diagnostics.leftTrigger
                )
                analogTriggerMeter(
                    label: device.effectivePromptStyle == .playstation ? "R2" : "RT",
                    value: diagnostics.rightTrigger
                )
            }

            HStack(spacing: 8) {
                buttonPill(.leftShoulder)
                buttonPill(.options)
                buttonPill(.home)
                buttonPill(.menu)
                buttonPill(.rightShoulder)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(softBg))
    }

    private func analogTriggerMeter(label: String, value: Double) -> some View {
        let clamped = max(0, min(1, value))
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(label)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(ink)
                Spacer()
                Text(String(format: "%.2f", clamped))
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(mutedInk)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ink.opacity(0.10))
                    Capsule()
                        .fill(clamped > 0.02 ? accentBlue : ink.opacity(0.25))
                        .frame(width: max(4, geo.size.width * clamped))
                }
            }
            .frame(height: 6)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Live Button Schematic (D-Pad, Hardware Silhouette, Face Diamond, L3/R3)

    private var liveButtonsSchematicCard: some View {
        VStack(spacing: 16) {
            HStack(alignment: .center, spacing: 18) {
                // D-Pad Cross
                VStack(spacing: 4) {
                    miniKey(.dpadUp, symbol: "▲")
                    HStack(spacing: 4) {
                        miniKey(.dpadLeft, symbol: "◀")
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(ink.opacity(0.08))
                            .frame(width: 24, height: 24)
                        miniKey(.dpadRight, symbol: "▶")
                    }
                    miniKey(.dpadDown, symbol: "▼")
                }

                Spacer(minLength: 8)

                // Center Hardware Silhouette
                VStack(spacing: 8) {
                    HardwareControllerIconView(kind: device.kind, baseWidth: 96, color: ink)
                    HStack(spacing: 8) {
                        buttonPill(.leftThumbstickButton)
                        buttonPill(.rightThumbstickButton)
                    }
                }

                Spacer(minLength: 8)

                // Face Buttons Diamond (auto-adapting Xbox / PS / Switch glyphs)
                let style = device.effectivePromptStyle
                VStack(spacing: 4) {
                    faceCircle(.north, label: GamepadButtonID.north.glyphLabel(for: style))
                    HStack(spacing: 22) {
                        faceCircle(.west, label: GamepadButtonID.west.glyphLabel(for: style))
                        faceCircle(.east, label: GamepadButtonID.east.glyphLabel(for: style))
                    }
                    faceCircle(.south, label: GamepadButtonID.south.glyphLabel(for: style))
                }
            }
            .padding(.vertical, 8)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(softBg))
    }

    private func buttonPill(_ id: GamepadButtonID) -> some View {
        let pressed = diagnostics.pressedButtons.contains(id)
        let label = id.glyphLabel(for: device.effectivePromptStyle)
        return Text(label)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(pressed ? Color.white : ink.opacity(0.76))
            .padding(.horizontal, 10)
            .frame(height: 24)
            .frame(maxWidth: .infinity)
            .background(
                Capsule()
                    .fill(pressed ? accentBlue : ink.opacity(0.08))
            )
    }

    private func miniKey(_ id: GamepadButtonID, symbol: String) -> some View {
        let pressed = diagnostics.pressedButtons.contains(id)
        return Text(symbol)
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(pressed ? Color.white : ink.opacity(0.72))
            .frame(width: 24, height: 24)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(pressed ? accentBlue : ink.opacity(0.09))
            )
    }

    private func faceCircle(_ id: GamepadButtonID, label: String) -> some View {
        let pressed = diagnostics.pressedButtons.contains(id)
        return Text(label)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(pressed ? Color.white : ink.opacity(0.84))
            .frame(width: 28, height: 28)
            .background(
                Circle()
                    .fill(pressed ? accentBlue : ink.opacity(0.10))
            )
    }

    // MARK: - Dual Thumbstick XY Circularity Radars (HardwareTester Idea)

    private var dualStickCircularityCard: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Stick Circularity & Drift")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(ink)
                Spacer()
                Button("Reset Trace", action: onResetCircularity)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(mutedInk)
                    .buttonStyle(.plain)
            }

            HStack(spacing: 16) {
                stickRadarView(
                    title: "Left Stick",
                    vector: diagnostics.leftStick,
                    circularity: diagnostics.leftCircularity,
                    deadzoneFraction: Double(device.deadzonePercent) / 100.0
                )
                stickRadarView(
                    title: "Right Stick",
                    vector: diagnostics.rightStick,
                    circularity: diagnostics.rightCircularity,
                    deadzoneFraction: Double(device.deadzonePercent) / 100.0
                )
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(softBg))
    }

    private func stickRadarView(
        title: String,
        vector: StickAxisVector,
        circularity: CircularityAnalyzer,
        deadzoneFraction: Double
    ) -> some View {
        VStack(spacing: 7) {
            Canvas { context, size in
                let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
                let radius = min(size.width, size.height) * 0.42

                // Outer ideal unit circle
                let outer = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                context.stroke(outer, with: .color(ink.opacity(0.16)), lineWidth: 1)

                // Hairline cross axes
                var axes = Path()
                axes.move(to: CGPoint(x: center.x - radius, y: center.y))
                axes.addLine(to: CGPoint(x: center.x + radius, y: center.y))
                axes.move(to: CGPoint(x: center.x, y: center.y - radius))
                axes.addLine(to: CGPoint(x: center.x, y: center.y + radius))
                context.stroke(axes, with: .color(ink.opacity(0.10)), lineWidth: 1)

                // Inner deadzone circle
                let dzR = radius * CGFloat(max(0.03, deadzoneFraction))
                let dzPath = Path(ellipseIn: CGRect(x: center.x - dzR, y: center.y - dzR, width: dzR * 2, height: dzR * 2))
                context.fill(dzPath, with: .color(accentBlue.opacity(0.14)))
                context.stroke(dzPath, with: .color(accentBlue.opacity(0.42)), lineWidth: 1)

                // 36-sector circularity polygon trace
                if circularity.coveredSectors >= 3 {
                    var poly = Path()
                    var started = false
                    for i in 0..<CircularityAnalyzer.sectorCount {
                        let rVal = circularity.sectorMaxRadius[i]
                        guard rVal > 0.01 else { continue }
                        let theta = (Double(i) / Double(CircularityAnalyzer.sectorCount)) * 2.0 * .pi
                        let px = center.x + CGFloat(cos(theta) * rVal) * radius
                        let py = center.y - CGFloat(sin(theta) * rVal) * radius
                        if !started {
                            poly.move(to: CGPoint(x: px, y: py))
                            started = true
                        } else {
                            poly.addLine(to: CGPoint(x: px, y: py))
                        }
                    }
                    poly.closeSubpath()
                    context.fill(poly, with: .color(accentBlue.opacity(0.18)))
                    context.stroke(poly, with: .color(accentBlue.opacity(0.85)), lineWidth: 1.4)
                }

                // Live thumbstick crosshair dot
                let dotX = center.x + CGFloat(vector.x) * radius
                let dotY = center.y - CGFloat(vector.y) * radius
                var stem = Path()
                stem.move(to: center)
                stem.addLine(to: CGPoint(x: dotX, y: dotY))
                context.stroke(stem, with: .color(ink.opacity(0.35)), lineWidth: 1.2)

                let dot = Path(ellipseIn: CGRect(x: dotX - 4.5, y: dotY - 4.5, width: 9, height: 9))
                context.fill(dot, with: .color(ink))
            }
            .frame(width: 118, height: 118)

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(ink)
                Text(String(format: "X %+.2f  Y %+.2f", vector.x, vector.y))
                    .font(.system(size: 10.5, weight: .regular).monospacedDigit())
                    .foregroundStyle(mutedInk)
                Text(circularity.coveredSectors > 0 ? String(format: "Avg Error %.1f%%", circularity.averageErrorPercent) : "Rotate 360° to test")
                    .font(.system(size: 10.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(circularity.averageErrorPercent > 11.0 ? Color(hex: 0xF26D78) : mutedInk)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Tuning Controls & Dual-Motor Vibration Test

    private var tuningAndRumbleCard: some View {
        VStack(alignment: .leading, spacing: 13) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Stick Deadzone")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(ink)
                    Spacer()
                    Text("\(device.deadzonePercent)%")
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(mutedInk)
                }
                FlatDeadzoneSlider(
                    percent: device.deadzonePercent,
                    trackColor: ink.opacity(0.12),
                    fillColor: accentBlue,
                    thumbColor: isDark ? Color.white : Color(hex: 0x101217),
                    onChange: onUpdateDeadzone
                )
            }

            HStack(spacing: 8) {
                Text("Prompts")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ink)
                Spacer()
                HStack(spacing: 2) {
                    ForEach(ControllerPromptStyle.allCases) { style in
                        let selected = device.promptStyle == style
                        Button {
                            onUpdatePromptStyle(style)
                        } label: {
                            Text(style.shortLabel)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(selected ? (isDark ? Color(hex: 0x0A0B0E) : .white) : mutedInk)
                                .padding(.horizontal, 8)
                                .frame(height: 22)
                                .background(
                                    Capsule().fill(selected ? ink : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(2)
                .background(Capsule().fill(ink.opacity(0.07)))
            }

            HStack {
                Text("Vibration")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(ink)
                Spacer()
                HStack(spacing: 6) {
                    rumbleButton("Left") { onTestRumble(true, false) }
                    rumbleButton("Right") { onTestRumble(false, true) }
                    Button(action: onToggleVibration) {
                        Text(device.vibrationEnabled ? "On" : "Off")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(device.vibrationEnabled ? Color.white : mutedInk)
                            .padding(.horizontal, 10)
                            .frame(height: 24)
                            .background(Capsule().fill(device.vibrationEnabled ? accentBlue : ink.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(softBg))
    }

    private func rumbleButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(ink)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(ink.opacity(0.08)))
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.95))
    }
}

private struct FlatDeadzoneSlider: View {
    let percent: Int
    let trackColor: Color
    let fillColor: Color
    let thumbColor: Color
    let onChange: (Int) -> Void

    var body: some View {
        let fraction = max(0.0, min(1.0, Double(percent) / 25.0))
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let thumbX = w * CGFloat(fraction)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(trackColor)
                    .frame(height: 5)
                Capsule()
                    .fill(fillColor)
                    .frame(width: max(5, thumbX), height: 5)
                Circle()
                    .fill(thumbColor)
                    .frame(width: 14, height: 14)
                    .offset(x: max(0, min(w - 14, thumbX - 7)))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let clamped = max(0, min(1, value.location.x / w))
                        onChange(Int((clamped * 25.0).rounded()))
                    }
            )
        }
        .frame(height: 18)
    }
}

private struct TesterBareCloseGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 5.5 * sx, y: 5.5 * sy))
        path.addLine(to: CGPoint(x: 18.5 * sx, y: 18.5 * sy))
        path.move(to: CGPoint(x: 18.5 * sx, y: 5.5 * sy))
        path.addLine(to: CGPoint(x: 5.5 * sx, y: 18.5 * sy))
        return path
    }
}
