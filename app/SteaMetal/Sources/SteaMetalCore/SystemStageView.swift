import SwiftUI

// MARK: - System Tab View (Hardware Spec, Background Auto-Update Layer, Runtime & Appearance)

public struct SystemStageView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let hardware: MacHardwareSpec
    public let updateChecker: AutoUpdateChecker
    public let appearance: SteaMetalAppearance
    public let isGpuGuardEnabled: Bool
    public let onCheckUpdatesNow: () -> Void
    public let onToggleAutoUpdate: () -> Void
    public let onToggleGpuGuard: () -> Void
    public let onToggleAppearance: () -> Void

    public init(
        hardware: MacHardwareSpec,
        updateChecker: AutoUpdateChecker,
        appearance: SteaMetalAppearance,
        isGpuGuardEnabled: Bool,
        onCheckUpdatesNow: @escaping () -> Void = {},
        onToggleAutoUpdate: @escaping () -> Void = {},
        onToggleGpuGuard: @escaping () -> Void = {},
        onToggleAppearance: @escaping () -> Void = {}
    ) {
        self.hardware = hardware
        self.updateChecker = updateChecker
        self.appearance = appearance
        self.isGpuGuardEnabled = isGpuGuardEnabled
        self.onCheckUpdatesNow = onCheckUpdatesNow
        self.onToggleAutoUpdate = onToggleAutoUpdate
        self.onToggleGpuGuard = onToggleGpuGuard
        self.onToggleAppearance = onToggleAppearance
    }

    private var isDark: Bool { theme.isDark }
    private var ink: Color { theme.primaryInk }
    private var mutedInk: Color { theme.mutedInk }
    private var cardBg: Color { ControllersDrawerSpec.softSurfaceFill(isDark: isDark) }
    private var borderStroke: Color { ControllersDrawerSpec.borderStroke(isDark: isDark) }
    private var accentBlue: Color { Color(hex: 0x1C72E2) }

    public var body: some View {
        let content = VStack(alignment: .leading, spacing: 18) {
            // Hardware Profile Card
            systemCard(title: "Apple Silicon Hardware") {
                HStack(spacing: 12) {
                    specTile("Chip", hardware.chipName)
                    specTile("GPU", "\(hardware.gpuCores)-Core  \(String(format: "%.1f TF", hardware.estimatedTFLOPS))")
                    specTile("Unified Memory", "\(hardware.unifiedMemoryGB) GB  \(Int(hardware.memoryBandwidthGBs)) GB/s")
                    specTile("Free Storage", String(format: "%.0f GB APFS", hardware.availableStorageGB))
                }
            }

            // Background Auto-Update Layer Card
            systemCard(title: "Automatic Updates") {
                VStack(spacing: 12) {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("SteaMetal v\(updateChecker.currentVersion.description)")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(ink)
                            Text(updateChecker.status.shortLabel)
                                .font(.system(size: 12, weight: .regular))
                                .foregroundStyle(mutedInk)
                        }
                        Spacer()
                        Button(action: onCheckUpdatesNow) {
                            Text("Check Now")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .frame(height: 32)
                                .background(Capsule().fill(ControllersDrawerSpec.navyBridgeGradient))
                        }
                        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
                    }

                    Rectangle()
                        .fill(ControllersDrawerSpec.hairlineColor(isDark: isDark))
                        .frame(height: 1)

                    toggleRow(
                        title: "Check quietly at launch",
                        subtitle: "Uses conditional ETag caching in the background with zero launch delay.",
                        isOn: updateChecker.isAutoCheckEnabled,
                        action: onToggleAutoUpdate
                    )
                }
            }

            // Native Engine & Appearance Settings
            systemCard(title: "Runtime & Appearance") {
                VStack(spacing: 12) {
                    toggleRow(
                        title: "Automatic GPU Guard",
                        subtitle: "Temporarily pauses idle browser GPU helpers while playing, resuming cleanly on exit.",
                        isOn: isGpuGuardEnabled,
                        action: onToggleGpuGuard
                    )

                    Rectangle()
                        .fill(ControllersDrawerSpec.hairlineColor(isDark: isDark))
                        .frame(height: 1)

                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Appearance")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(ink)
                            Text(appearance == .dark ? "Obsidian Dark" : "Ceramic Light")
                                .font(.system(size: 11.5, weight: .regular))
                                .foregroundStyle(mutedInk)
                        }
                        Spacer()
                        Button(action: onToggleAppearance) {
                            Text(appearance == .dark ? "Switch to Light" : "Switch to Dark")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(ink)
                                .padding(.horizontal, 14)
                                .frame(height: 30)
                                .background(Capsule().fill(ink.opacity(0.08)))
                        }
                        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
                    }
                }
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

    private func systemCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(ink)
            content()
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(shape.fill(cardBg))
        .overlay(shape.strokeBorder(borderStroke, lineWidth: 1))
    }

    private func specTile(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(mutedInk)
            Text(value)
                .font(.system(size: 13, weight: .semibold).monospacedDigit())
                .foregroundStyle(ink)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(ink.opacity(isDark ? 0.04 : 0.035)))
    }

    private func toggleRow(title: String, subtitle: String, isOn: Bool, action: @escaping () -> Void) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(ink)
                Text(subtitle)
                    .font(.system(size: 11.5, weight: .regular))
                    .foregroundStyle(mutedInk)
            }
            Spacer()
            Button(action: action) {
                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? accentBlue : ink.opacity(0.14))
                        .frame(width: 40, height: 22)
                    Circle()
                        .fill(Color.white)
                        .frame(width: 18, height: 18)
                        .padding(2)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(isOn ? "On" : "Off")
        }
    }
}
