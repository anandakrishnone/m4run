import SwiftUI

// MARK: - Pre-Install Playability & Spec Readiness Sheet (Compat Loop 5)

public struct PlayabilityReportSheetView: View {
    @Environment(\.steametalTheme) private var theme

    public let game: GameLibraryItem
    public let hardware: MacHardwareSpec
    public let report: PlayabilityReport
    public let onClose: () -> Void
    public let onProceedInstallOrPlay: () -> Void

    public init(
        game: GameLibraryItem,
        hardware: MacHardwareSpec,
        report: PlayabilityReport,
        onClose: @escaping () -> Void,
        onProceedInstallOrPlay: @escaping () -> Void
    ) {
        self.game = game
        self.hardware = hardware
        self.report = report
        self.onClose = onClose
        self.onProceedInstallOrPlay = onProceedInstallOrPlay
    }

    private var isDark: Bool { theme.isDark }
    private var ink: Color { ControllersDrawerSpec.primaryInk(isDark: isDark) }
    private var mutedInk: Color { ControllersDrawerSpec.mutedInk(isDark: isDark) }
    private var softBg: Color { ControllersDrawerSpec.softSurfaceFill(isDark: isDark) }

    private var verdictAccentColor: Color {
        switch report.verdict {
        case .runsGreat: return Color(hex: 0x30C48D)
        case .playable: return Color(hex: 0x1C72E2)
        case .tweaksNeeded, .lowStorage: return Color(hex: 0xF5A623)
        case .unsupported: return Color(hex: 0xF26D78)
        }
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(game.title)
                        .font(.system(size: 17, weight: .semibold))
                        .tracking(-0.35)
                        .foregroundStyle(ink)
                    Text("\(hardware.chipName)  \(hardware.unifiedMemoryGB) GB Unified  \(hardware.gpuCores)-Core GPU")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(mutedInk)
                }
                Spacer()
                Text(report.verdict.rawValue)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(verdictAccentColor)
                    .padding(.horizontal, 12)
                    .frame(height: 26)
                    .background(Capsule().fill(verdictAccentColor.opacity(0.14)))

                Button(action: onClose) {
                    SheetBareCloseGlyph()
                        .stroke(ink, style: StrokeStyle(lineWidth: 1.85, lineCap: .round))
                        .frame(width: 13, height: 13)
                        .opacity(0.6)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close Playability Report")
            }
            .padding(.top, 22)
            .padding(.horizontal, 24)

            Rectangle()
                .fill(ControllersDrawerSpec.hairlineColor(isDark: isDark))
                .frame(height: 1)
                .padding(.horizontal, 24)
                .padding(.top, 16)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(report.headline)
                        .font(.system(size: 20, weight: .semibold))
                        .tracking(-0.45)
                        .foregroundStyle(ink)
                    Text(report.summary)
                        .font(.system(size: 12.5, weight: .regular))
                        .foregroundStyle(mutedInk)
                        .lineSpacing(3)
                }

                // Key Metrics Grid (Pure Flat 2D)
                HStack(spacing: 10) {
                    metricTile(
                        label: "Estimated FPS",
                        value: report.predictedAvgFPS > 0 ? "\(report.predictedAvgFPS) FPS" : "Blocked",
                        sub: report.predictedLow1PctFPS > 0 ? "1% Low \(report.predictedLow1PctFPS)" : report.primaryBottleneck.rawValue
                    )
                    metricTile(
                        label: "Recommended",
                        value: report.recommendedResolution,
                        sub: report.recommendedBackend
                    )
                    metricTile(
                        label: "MetalFX",
                        value: report.recommendedMetalFX,
                        sub: report.confidence.rawValue
                    )
                }

                // Memory & Storage Fit Bars
                VStack(spacing: 12) {
                    capacityBar(
                        label: "Unified Memory Footprint",
                        detail: String(format: "%.1f GB needed / %.1f GB available pool", report.estimatedMemoryGB, report.availableMemoryPoolGB),
                        fraction: report.estimatedMemoryGB / max(1.0, report.availableMemoryPoolGB),
                        warn: report.estimatedMemoryGB > report.availableMemoryPoolGB * 0.94
                    )
                    capacityBar(
                        label: "Storage Space (Game + Shader Cache)",
                        detail: String(format: "%.1f GB needed / %.0f GB free", report.requiredSpaceGB, report.availableSpaceGB),
                        fraction: report.requiredSpaceGB / max(1.0, report.availableSpaceGB),
                        warn: report.requiredSpaceGB > report.availableSpaceGB
                    )
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(softBg))

                // Plain-English Recommendations
                VStack(alignment: .leading, spacing: 6) {
                    Text("Before You Install")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(mutedInk)
                    ForEach(report.recommendations, id: \.self) { rec in
                        Text(rec)
                            .font(.system(size: 12.5, weight: .regular))
                            .foregroundStyle(ink.opacity(0.88))
                    }
                }

                // Footer Actions
                HStack(spacing: 10) {
                    Spacer()
                    Button("Close", action: onClose)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 18)
                        .frame(height: 36)
                        .background(Capsule().fill(softBg))
                        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))

                    if report.verdict.isInstallRecommended {
                        Button(action: onProceedInstallOrPlay) {
                            Text(game.installed ? "Launch with Preset" : "Install with Preset")
                                .font(.system(size: 12.5, weight: .semibold))
                                .foregroundStyle(theme.ctaForeground)
                                .padding(.horizontal, 20)
                                .frame(height: 36)
                                .background(Capsule().fill(theme.ctaBackground))
                        }
                        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
                    }
                }
                .padding(.top, 4)
            }
            .padding(24)
        }
        .frame(width: 560)
        .background(shape.fill(ControllersDrawerSpec.surfaceFill(isDark: isDark)))
        .overlay(shape.strokeBorder(ControllersDrawerSpec.borderStroke(isDark: isDark), lineWidth: 1))
        .clipShape(shape)
    }

    private func metricTile(label: String, value: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(mutedInk)
            Text(value)
                .font(.system(size: 15, weight: .semibold).monospacedDigit())
                .foregroundStyle(ink)
                .lineLimit(1)
            Text(sub)
                .font(.system(size: 10.5, weight: .regular))
                .foregroundStyle(mutedInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(softBg))
    }

    private func capacityBar(label: String, detail: String, fraction: Double, warn: Bool) -> some View {
        let clamped = max(0.04, min(1.0, fraction))
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(label)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(ink)
                Spacer()
                Text(detail)
                    .font(.system(size: 11, weight: .regular).monospacedDigit())
                    .foregroundStyle(warn ? Color(hex: 0xF26D78) : mutedInk)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ink.opacity(0.10))
                    Capsule()
                        .fill(warn ? Color(hex: 0xF26D78) : Color(hex: 0x1C72E2))
                        .frame(width: geo.size.width * clamped)
                }
            }
            .frame(height: 5)
        }
    }
}

// MARK: - Whisper-Quiet Adaptive Gamepad Navigation Bar

public struct ControllerNavHintBar: View {
    @Environment(\.steametalTheme) private var theme

    public let style: ControllerPromptStyle
    public let contextHints: [(button: String, action: String)]

    public init(style: ControllerPromptStyle, isDrawerOrModalOpen: Bool = false) {
        self.style = style
        let a = GamepadButtonID.south.glyphLabel(for: style)
        let b = GamepadButtonID.east.glyphLabel(for: style)
        let x = GamepadButtonID.west.glyphLabel(for: style)
        let y = GamepadButtonID.north.glyphLabel(for: style)
        let lb = GamepadButtonID.leftShoulder.glyphLabel(for: style)
        let rb = GamepadButtonID.rightShoulder.glyphLabel(for: style)
        if isDrawerOrModalOpen {
            self.contextHints = [(a, "Select"), (b, "Close")]
        } else {
            self.contextHints = [
                (a, "Play"),
                (x, "Tune"),
                (y, "Controllers"),
                ("\(lb)/\(rb)", "Tabs"),
                (b, "Back")
            ]
        }
    }

    public var body: some View {
        HStack(spacing: 14) {
            ForEach(Array(contextHints.enumerated()), id: \.offset) { _, hint in
                HStack(spacing: 5) {
                    Text(hint.button)
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 6)
                        .frame(height: 18)
                        .background(Capsule().fill(theme.primaryInk.opacity(0.12)))
                    Text(hint.action)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(theme.mutedInk)
                }
            }
        }
        .padding(.horizontal, 14)
        .frame(height: 30)
        .background(
            Capsule()
                .fill(theme.pillSurfaceFill)
                .overlay(Capsule().strokeBorder(theme.pillSurfaceBorder, lineWidth: 1))
        )
    }
}

private struct SheetBareCloseGlyph: Shape {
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
