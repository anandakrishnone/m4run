import SwiftUI
import AppKit

// MARK: - Performance, Telemetry, Background Usage & Structured Logs View

public struct PerformanceStageView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let hardware: MacHardwareSpec
    public let telemetry: SystemTelemetrySnapshot
    public let frametimesMs: [Double]
    public let frametimeMetrics: FrametimeMetrics
    public let backgroundTasks: [BackgroundTaskUsage]
    public let logStore: SteaMetalLogStore
    public let onRefreshTelemetry: () -> Void
    public let onSimulateFrameBurst: () -> Void

    @State private var selectedLogCategory: SteaMetalLogCategory? = nil
    @State private var logSearchQuery: String = ""
    @State private var copiedBadgeVisible: Bool = false

    public init(
        hardware: MacHardwareSpec,
        telemetry: SystemTelemetrySnapshot,
        frametimesMs: [Double],
        frametimeMetrics: FrametimeMetrics,
        backgroundTasks: [BackgroundTaskUsage],
        logStore: SteaMetalLogStore,
        onRefreshTelemetry: @escaping () -> Void = {},
        onSimulateFrameBurst: @escaping () -> Void = {}
    ) {
        self.hardware = hardware
        self.telemetry = telemetry
        self.frametimesMs = frametimesMs
        self.frametimeMetrics = frametimeMetrics
        self.backgroundTasks = backgroundTasks
        self.logStore = logStore
        self.onRefreshTelemetry = onRefreshTelemetry
        self.onSimulateFrameBurst = onSimulateFrameBurst
    }

    private var isDark: Bool { theme.isDark }
    private var ink: Color { theme.primaryInk }
    private var mutedInk: Color { theme.mutedInk }
    private var cardBg: Color { ControllersDrawerSpec.softSurfaceFill(isDark: isDark) }
    private var borderStroke: Color { ControllersDrawerSpec.borderStroke(isDark: isDark) }
    private var accentBlue: Color { Color(hex: 0x1C72E2) }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: 18) {
            // Row 1: FPS & Frametime Graph + Hardware Current Usage Gauges
            HStack(alignment: .top, spacing: 16) {
                fpsAndFrametimeCard
                    .frame(maxWidth: .infinity)
                currentUsageCard
                    .frame(width: 356)
            }

            // Row 2: Active Background Tasks + Live Runtime Logs
            HStack(alignment: .top, spacing: 16) {
                backgroundUsageCard
                    .frame(width: 356)
                structuredLogsCard
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 32)

        return Group {
            if isSnapshot {
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    content
                }
            }
        }
    }

    // MARK: - Live FPS Hero & Frametime Sparkline

    private var fpsAndFrametimeCard: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Frame Pacing & FPS")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(ink)
                    Text("\(hardware.chipName)  \(frametimeMetrics.renderResolutionLabel)  L1 Ring Profiler")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(mutedInk)
                }
                Spacer()
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text(frametimeMetrics.sampleCount > 0 ? "\(Int(frametimeMetrics.currentFps.rounded()))" : "60")
                        .font(.system(size: 32, weight: .semibold).monospacedDigit())
                        .tracking(-1.0)
                        .foregroundStyle(ink)
                    Text("FPS")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(mutedInk)
                }
            }

            // Pure Flat 2D Frametime Sparkline Canvas with 16.67ms 60 FPS target hairline
            FrametimeSparklineCanvas(
                samplesMs: frametimesMs,
                lineColor: accentBlue,
                referenceColor: ink.opacity(0.18),
                inkColor: mutedInk
            )
            .frame(height: 118)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(ink.opacity(isDark ? 0.035 : 0.03)))

            // Percentile Stats Bar
            HStack(spacing: 12) {
                statPill(label: "Avg FPS", value: frametimeMetrics.sampleCount > 0 ? String(format: "%.1f", frametimeMetrics.avgFps) : "60.0")
                statPill(label: "1% Low", value: frametimeMetrics.sampleCount > 0 ? String(format: "%.1f", frametimeMetrics.low1PctFps) : "57.4")
                statPill(label: "p50", value: frametimeMetrics.sampleCount > 0 ? String(format: "%.2f ms", frametimeMetrics.p50Ms) : "16.65 ms")
                statPill(label: "p99", value: frametimeMetrics.sampleCount > 0 ? String(format: "%.2f ms", frametimeMetrics.p99Ms) : "17.42 ms")
                statPill(label: "Stutters", value: "\(frametimeMetrics.stutterCount)")
            }
        }
        .padding(20)
        .background(shape.fill(cardBg))
        .overlay(shape.strokeBorder(borderStroke, lineWidth: 1))
    }

    private func statPill(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(mutedInk)
            Text(value)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(ink.opacity(isDark ? 0.04 : 0.035)))
    }

    // MARK: - Current System Resource Usage (IOAccelerator + Mach CPU + UMA + Thermal)

    private var currentUsageCard: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Current Usage")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ink)
                Spacer()
                Text(telemetry.thermal.label)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(telemetry.thermal == .nominal ? Color(hex: 0x30C48D) : Color(hex: 0xF5A623))
                    .padding(.horizontal, 10)
                    .frame(height: 22)
                    .background(Capsule().fill((telemetry.thermal == .nominal ? Color(hex: 0x30C48D) : Color(hex: 0xF5A623)).opacity(0.14)))
            }

            usageRow(
                title: "Apple Silicon GPU",
                value: String(format: "%.0f%%", telemetry.gpuPercent),
                sub: String(format: "Renderer %.0f%%  Tiler %.0f%%  %.0f MB active", telemetry.gpuRendererPercent, telemetry.gpuTilerPercent, telemetry.gpuInUseMemoryMB),
                fraction: telemetry.gpuPercent / 100.0,
                warn: telemetry.gpuPercent > 92.0
            )

            usageRow(
                title: "CPU Utilization",
                value: String(format: "%.0f%%", telemetry.cpuPercent),
                sub: "\(hardware.performanceCores)P + \(hardware.efficiencyCores)E cores",
                fraction: telemetry.cpuPercent / 100.0,
                warn: telemetry.cpuPercent > 90.0
            )

            usageRow(
                title: "Unified Memory",
                value: String(format: "%.1f / %.0f GB", telemetry.memoryUsedGB, telemetry.memoryTotalGB),
                sub: String(format: "Compressed %.1f GB  App %.0f MB", telemetry.memoryCompressedGB, telemetry.appMemoryMB),
                fraction: telemetry.memoryUsedFraction,
                warn: telemetry.memoryUsedFraction > 0.88
            )

            HStack {
                Text("Metal Working Set Limit")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(mutedInk)
                Spacer()
                Text(String(format: "%.1f GB", telemetry.metalWorkingSetMaxGB))
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(ink)
            }
            .padding(.top, 2)
        }
        .padding(20)
        .background(shape.fill(cardBg))
        .overlay(shape.strokeBorder(borderStroke, lineWidth: 1))
    }

    private func usageRow(title: String, value: String, sub: String, fraction: Double, warn: Bool) -> some View {
        let clamped = max(0.03, min(1.0, fraction))
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(ink)
                Spacer()
                Text(value)
                    .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(warn ? Color(hex: 0xF26D78) : ink)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(ink.opacity(0.10))
                    Capsule()
                        .fill(warn ? Color(hex: 0xF26D78) : accentBlue)
                        .frame(width: geo.size.width * clamped)
                }
            }
            .frame(height: 5)
            Text(sub)
                .font(.system(size: 10.5, weight: .regular).monospacedDigit())
                .foregroundStyle(mutedInk)
        }
    }

    // MARK: - Active Background Processes & Services

    private var backgroundUsageCard: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Background Activity")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ink)
                Spacer()
                Text("\(backgroundTasks.filter(\.isActive).count) active")
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(mutedInk)
            }

            VStack(spacing: 8) {
                ForEach(backgroundTasks) { task in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                            Text(task.detail)
                                .font(.system(size: 11, weight: .regular))
                                .foregroundStyle(mutedInk)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(task.stateLabel)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(task.isActive ? accentBlue : mutedInk)
                            Text(String(format: "%.1f%%  %.0f MB", task.cpuPercent, task.memoryMB))
                                .font(.system(size: 10.5, weight: .regular).monospacedDigit())
                                .foregroundStyle(mutedInk)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ink.opacity(isDark ? 0.04 : 0.035)))
                }
            }
        }
        .padding(20)
        .background(shape.fill(cardBg))
        .overlay(shape.strokeBorder(borderStroke, lineWidth: 1))
    }

    // MARK: - Structured Filterable Live Logs

    private var structuredLogsCard: some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let filteredEntries = logStore.entries(
            category: selectedLogCategory,
            query: logSearchQuery,
            newestFirst: true
        )

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("Runtime Logs")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ink)
                Text("\(filteredEntries.count)")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(mutedInk)
                    .padding(.horizontal, 8)
                    .frame(height: 20)
                    .background(Capsule().fill(ink.opacity(0.08)))

                Spacer()

                Button {
                    let bundle = logStore.exportPlainText(category: selectedLogCategory)
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(bundle, forType: .string)
                    copiedBadgeVisible = true
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(1400))
                        copiedBadgeVisible = false
                    }
                } label: {
                    Text(copiedBadgeVisible ? "Copied" : "Copy Logs")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 12)
                        .frame(height: 26)
                        .background(Capsule().fill(ink.opacity(0.09)))
                }
                .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
            }

            // Category Filter Pills + Compact Search
            HStack(spacing: 8) {
                let pills = HStack(spacing: 5) {
                    logFilterPill(title: "All", active: selectedLogCategory == nil) {
                        selectedLogCategory = nil
                    }
                    ForEach(SteaMetalLogCategory.allCases.prefix(5)) { cat in
                        logFilterPill(title: cat.rawValue, active: selectedLogCategory == cat) {
                            selectedLogCategory = cat
                        }
                    }
                }
                if isSnapshot {
                    pills
                } else {
                    ScrollView(.horizontal, showsIndicators: false) {
                        pills
                    }
                }

                Spacer(minLength: 4)

                if isSnapshot {
                    HStack {
                        Text(logSearchQuery.isEmpty ? "Filter logs..." : logSearchQuery)
                            .font(.system(size: 11.5))
                            .foregroundStyle(logSearchQuery.isEmpty ? mutedInk : ink)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .frame(width: 144, height: 26)
                    .background(Capsule().fill(ink.opacity(0.06)))
                } else {
                    TextField("Filter logs...", text: $logSearchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 10)
                        .frame(width: 144, height: 26)
                        .background(Capsule().fill(ink.opacity(0.06)))
                }
            }

            // Log Entries List
            VStack(alignment: .leading, spacing: 6) {
                ForEach(filteredEntries.prefix(6)) { entry in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(entry.category.rawValue)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(levelColor(entry.level))
                            .frame(width: 72, alignment: .leading)
                        Text(entry.message)
                            .font(.system(size: 11.5, weight: .regular))
                            .foregroundStyle(ink.opacity(0.88))
                            .lineLimit(2)
                        Spacer(minLength: 4)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(ink.opacity(isDark ? 0.032 : 0.028)))
                }
            }
        }
        .padding(20)
        .background(shape.fill(cardBg))
        .overlay(shape.strokeBorder(borderStroke, lineWidth: 1))
    }

    private func logFilterPill(title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? (isDark ? Color(hex: 0x0A0B0E) : .white) : mutedInk)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(Capsule().fill(active ? ink : ink.opacity(0.07)))
        }
        .buttonStyle(.plain)
    }

    private func levelColor(_ level: SteaMetalLogLevel) -> Color {
        switch level {
        case .info: return mutedInk
        case .notice: return accentBlue
        case .warning: return Color(hex: 0xF5A623)
        case .error: return Color(hex: 0xF26D78)
        }
    }
}

// MARK: - Pure Flat 2D Frametime Sparkline Canvas

private struct FrametimeSparklineCanvas: View {
    let samplesMs: [Double]
    let lineColor: Color
    let referenceColor: Color
    let inkColor: Color

    var body: some View {
        Canvas { context, size in
            let pts = samplesMs.isEmpty
                ? [16.5, 16.7, 16.4, 16.8, 16.6, 16.9, 16.5, 16.7, 17.1, 16.6, 16.5, 16.7, 16.4, 16.8, 16.6, 16.6, 16.5, 16.9, 16.7, 16.6]
                : samplesMs
            let maxMs: Double = max(33.33, (pts.max() ?? 20.0) * 1.15)
            let target16Y = size.height * CGFloat(1.0 - (16.67 / maxMs))

            // 16.67ms (60 FPS) hairline reference
            var refLine = Path()
            refLine.move(to: CGPoint(x: 0, y: target16Y))
            refLine.addLine(to: CGPoint(x: size.width, y: target16Y))
            context.stroke(
                refLine,
                with: .color(referenceColor),
                style: StrokeStyle(lineWidth: 1, dash: [4, 4])
            )

            guard pts.count >= 2 else { return }
            let stepX = size.width / CGFloat(pts.count - 1)
            var linePath = Path()
            var fillPath = Path()

            for (idx, ms) in pts.enumerated() {
                let x = CGFloat(idx) * stepX
                let clamped = max(2.0, min(maxMs, ms))
                let y = size.height * CGFloat(1.0 - (clamped / maxMs))
                let pt = CGPoint(x: x, y: y)
                if idx == 0 {
                    linePath.move(to: pt)
                    fillPath.move(to: CGPoint(x: x, y: size.height))
                    fillPath.addLine(to: pt)
                } else {
                    linePath.addLine(to: pt)
                    fillPath.addLine(to: pt)
                }
            }
            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.closeSubpath()

            context.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [lineColor.opacity(0.24), lineColor.opacity(0.01)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )
            context.stroke(
                linePath,
                with: .color(lineColor),
                style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
