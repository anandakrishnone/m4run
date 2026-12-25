import SwiftUI
import AppKit

// MARK: - Locked Controllers Side Drawer Specification & Native Dual Stream Math

/// Canonical locked geometry, surface, and typography tokens for the floating right
/// Controllers Side Drawer (`372pt`, `28pt` radius, `1pt` hairline header, bare quiet `x`,
/// pure flat 2D with zero drop shadow).
public enum ControllersDrawerSpec {
    public static let width: CGFloat = 372.0
    public static let minHorizontalMargin: CGFloat = 36.0
    /// Clears HomeHeaderView's 36pt pills (y = 30...66pt) with a crisp 14pt breathing gap.
    public static let topInset: CGFloat = 80.0
    public static let trailingInset: CGFloat = 18.0
    public static let bottomInset: CGFloat = 18.0
    public static let cornerRadius: CGFloat = 28.0

    public static let darkSurfaceHex: UInt32 = 0x13151B
    public static let darkInkHex: UInt32 = 0xF4F5F7
    public static let darkBorderOpacity: Double = 0.10
    public static let darkScrimOpacity: Double = 0.34
    public static let darkCTAInkHex: UInt32 = 0x0A0B0E

    public static let lightSurfaceHex: UInt32 = 0xFFFFFF
    public static let lightInkHex: UInt32 = 0x101217
    public static let lightBorderOpacity: Double = 0.09
    public static let lightScrimOpacity: Double = 0.16
    public static let lightCTAInkHex: UInt32 = 0xFFFFFF

    public static let hairlineOpacity: Double = 0.08
    public static let headerTopPadding: CGFloat = 24.0
    public static let headerHorizontalPadding: CGFloat = 24.0
    public static let headerDividerSpacing: CGFloat = 16.0

    public static let headerTitleSize: CGFloat = 17.0
    public static let headerTitleTracking: CGFloat = -0.425
    public static let closeGlyphSize: CGFloat = 13.0
    public static let closeStrokeWidth: CGFloat = 1.85
    public static let closeHitTarget: CGFloat = 28.0
    public static let closeBaseOpacity: Double = 0.56

    public static let emptyTitle: String = "No controller connected"
    public static let emptySubtitle: String = "Supports wireless Bluetooth and wired USB-C controllers natively."
    public static let bluetoothButtonLabel: String = "Open Bluetooth Settings"
    public static let headerTitle: String = "Controllers"

    public static let emptyTitleSize: CGFloat = 19.0
    public static let emptyTitleTracking: CGFloat = -0.494
    public static let emptySubtitleSize: CGFloat = 12.5
    public static let copyTopSpacing: CGFloat = 24.0
    public static let connectionRowTopSpacing: CGFloat = 20.0
    public static let connectionLabelSize: CGFloat = 11.5
    public static let ctaHeight: CGFloat = 40.0
    public static let ctaFontSize: CGFloat = 12.5

    public static let bluetoothSettingsURLString = "x-apple.systempreferences:com.apple.BluetoothSettings"

    public static var bluetoothSettingsURL: URL {
        URL(string: bluetoothSettingsURLString)!
    }

    public static func surfaceFill(isDark: Bool) -> Color {
        Color(hex: isDark ? darkSurfaceHex : lightSurfaceHex)
    }

    public static func borderStroke(isDark: Bool) -> Color {
        isDark
            ? Color.white.opacity(darkBorderOpacity)
            : Color(hex: lightInkHex, opacity: lightBorderOpacity)
    }

    public static func primaryInk(isDark: Bool) -> Color {
        Color(hex: isDark ? darkInkHex : lightInkHex)
    }

    public static func mutedInk(isDark: Bool) -> Color {
        primaryInk(isDark: isDark).opacity(isDark ? 0.58 : 0.56)
    }

    public static func hairlineColor(isDark: Bool) -> Color {
        isDark
            ? Color.white.opacity(hairlineOpacity)
            : Color(hex: lightInkHex, opacity: hairlineOpacity)
    }

    public static func scrimFill(isDark: Bool) -> Color {
        isDark
            ? Color.black.opacity(darkScrimOpacity)
            : Color(hex: lightInkHex, opacity: lightScrimOpacity)
    }

    public static func ctaFill(isDark: Bool) -> Color {
        Color(hex: isDark ? darkInkHex : lightInkHex)
    }

    public static func ctaInk(isDark: Bool) -> Color {
        Color(hex: isDark ? darkCTAInkHex : lightCTAInkHex)
    }

    @MainActor
    public static func openSystemBluetoothSettings() {
        NSWorkspace.shared.open(bluetoothSettingsURL)
    }
}

/// Pure seamless counter-flowing stream math for the locked `Native Dual Stream` empty state.
public enum NativeDualStreamMath {
    public static let topRowOrder: [HardwareControllerKind] = HardwareControllerKind.allCases
    public static let bottomRowOrder: [HardwareControllerKind] = [
        .switchPro, .generic, .dualsense, .joycon, .xbox, .ds4
    ]

    public static let topIconWidth: CGFloat = 44.0
    public static let bottomIconWidth: CGFloat = 34.0
    public static let topItemSpacing: CGFloat = 32.0
    public static let bottomItemSpacing: CGFloat = 34.0
    public static let rowVerticalSpacing: CGFloat = 20.0
    public static let topRowOpacity: Double = 0.95
    public static let bottomRowOpacity: Double = 0.88
    public static let topCycleDuration: TimeInterval = 22.0
    public static let bottomCycleDuration: TimeInterval = 29.0
    public static let edgeFadeStop: CGFloat = 0.18
    public static let defaultSnapshotTopPhase: Double = 0.10
    public static let defaultSnapshotBottomPhase: Double = 0.24

    public static func slotWidth(iconWidth: CGFloat, spacing: CGFloat) -> CGFloat {
        iconWidth + spacing
    }

    public static func singleSetWidth(count: Int, iconWidth: CGFloat, spacing: CGFloat) -> CGFloat {
        CGFloat(max(1, count)) * slotWidth(iconWidth: iconWidth, spacing: spacing)
    }

    /// Computes a mathematically seamless offset in `[-setWidth, 0]` for a two-set infinite strip.
    /// - `reverse == false`: glides smoothly leftward (`0 -> -setWidth`)
    /// - `reverse == true`: glides smoothly rightward (`-setWidth -> 0`)
    public static func seamlessOffset(
        elapsed: TimeInterval,
        duration: TimeInterval,
        setWidth: CGFloat,
        reverse: Bool
    ) -> CGFloat {
        guard duration > 0, setWidth > 0 else { return 0 }
        let raw = elapsed.truncatingRemainder(dividingBy: duration) / duration
        let phase = raw < 0 ? raw + 1.0 : raw
        return seamlessOffset(phase: phase, setWidth: setWidth, reverse: reverse)
    }

    public static func seamlessOffset(
        phase: Double,
        setWidth: CGFloat,
        reverse: Bool
    ) -> CGFloat {
        guard setWidth > 0 else { return 0 }
        let wrapped = phase.truncatingRemainder(dividingBy: 1.0)
        let normalized = wrapped < 0 ? wrapped + 1.0 : wrapped
        if reverse {
            return -setWidth * CGFloat(1.0 - normalized)
        }
        return -setWidth * CGFloat(normalized)
    }
}

// MARK: - Floating Right Controllers Side Drawer View

/// Locked floating right Controllers Side Drawer (`372pt`, `28pt` radius, pure flat 2D).
/// Hosts the locked `1pt` hairline header + bare quiet `x` close button and the
/// `Native Dual Stream` nothing-connected empty state.
public struct ControllersSideDrawerView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let drawerWidth: CGFloat
    public let snapshotTopPhase: Double
    public let snapshotBottomPhase: Double
    public let onClose: () -> Void
    public let onOpenBluetoothSettings: () -> Void

    @State private var isCloseHovered = false

    public init(
        drawerWidth: CGFloat = ControllersDrawerSpec.width,
        snapshotTopPhase: Double = NativeDualStreamMath.defaultSnapshotTopPhase,
        snapshotBottomPhase: Double = NativeDualStreamMath.defaultSnapshotBottomPhase,
        onClose: @escaping () -> Void = {},
        onOpenBluetoothSettings: @escaping () -> Void = {
            ControllersDrawerSpec.openSystemBluetoothSettings()
        }
    ) {
        self.drawerWidth = drawerWidth
        self.snapshotTopPhase = snapshotTopPhase
        self.snapshotBottomPhase = snapshotBottomPhase
        self.onClose = onClose
        self.onOpenBluetoothSettings = onOpenBluetoothSettings
    }

    private var isDark: Bool { theme.isDark }
    private var ink: Color { ControllersDrawerSpec.primaryInk(isDark: isDark) }
    private var mutedInk: Color { ControllersDrawerSpec.mutedInk(isDark: isDark) }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: ControllersDrawerSpec.cornerRadius, style: .continuous)

        VStack(spacing: 0) {
            drawerHeader

            // Locked 1pt inset hairline divider below header
            Rectangle()
                .fill(ControllersDrawerSpec.hairlineColor(isDark: isDark))
                .frame(height: 1)
                .padding(.horizontal, ControllersDrawerSpec.headerHorizontalPadding)
                .padding(.top, ControllersDrawerSpec.headerDividerSpacing)

            emptyNativeDualStreamBody

            bottomPrimaryCTA
                .padding(.horizontal, ControllersDrawerSpec.headerHorizontalPadding)
                .padding(.bottom, ControllersDrawerSpec.headerTopPadding)
        }
        .frame(width: drawerWidth)
        .frame(maxHeight: .infinity)
        .background(
            shape.fill(ControllersDrawerSpec.surfaceFill(isDark: isDark))
        )
        .overlay(
            shape.strokeBorder(ControllersDrawerSpec.borderStroke(isDark: isDark), lineWidth: 1)
        )
        .clipShape(shape)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(ControllersDrawerSpec.headerTitle)
    }

    // MARK: - Locked Drawer Header (Title + Bare Quiet X, No Background Circle)

    private var drawerHeader: some View {
        HStack(alignment: .center) {
            Text(ControllersDrawerSpec.headerTitle)
                .font(.system(size: ControllersDrawerSpec.headerTitleSize, weight: .semibold))
                .tracking(ControllersDrawerSpec.headerTitleTracking)
                .foregroundStyle(ink)

            Spacer(minLength: 12)

            Button(action: onClose) {
                DrawerBareCloseGlyph()
                    .stroke(
                        ink,
                        style: StrokeStyle(
                            lineWidth: ControllersDrawerSpec.closeStrokeWidth,
                            lineCap: .round
                        )
                    )
                    .frame(
                        width: ControllersDrawerSpec.closeGlyphSize,
                        height: ControllersDrawerSpec.closeGlyphSize
                    )
                    .opacity(isCloseHovered ? 1.0 : ControllersDrawerSpec.closeBaseOpacity)
                    .frame(
                        width: ControllersDrawerSpec.closeHitTarget,
                        height: ControllersDrawerSpec.closeHitTarget
                    )
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                guard !isSnapshot else { return }
                withAnimation(.easeInOut(duration: 0.16)) {
                    isCloseHovered = hovering
                }
            }
            .accessibilityLabel("Close Controllers")
        }
        .padding(.top, ControllersDrawerSpec.headerTopPadding)
        .padding(.horizontal, ControllersDrawerSpec.headerHorizontalPadding)
    }

    // MARK: - Locked Nothing-Connected Empty State (`Native Dual Stream`)

    private var emptyNativeDualStreamBody: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 20)

            // Edge-to-edge twin counter-flowing infinite MIT controller streams
            VStack(spacing: NativeDualStreamMath.rowVerticalSpacing) {
                ControllerInfiniteStreamRow(
                    order: NativeDualStreamMath.topRowOrder,
                    iconWidth: NativeDualStreamMath.topIconWidth,
                    itemSpacing: NativeDualStreamMath.topItemSpacing,
                    rowOpacity: NativeDualStreamMath.topRowOpacity,
                    cycleDuration: NativeDualStreamMath.topCycleDuration,
                    reverse: false,
                    viewportWidth: drawerWidth,
                    inkColor: ink,
                    snapshotPhase: snapshotTopPhase
                )

                ControllerInfiniteStreamRow(
                    order: NativeDualStreamMath.bottomRowOrder,
                    iconWidth: NativeDualStreamMath.bottomIconWidth,
                    itemSpacing: NativeDualStreamMath.bottomItemSpacing,
                    rowOpacity: NativeDualStreamMath.bottomRowOpacity,
                    cycleDuration: NativeDualStreamMath.bottomCycleDuration,
                    reverse: true,
                    viewportWidth: drawerWidth,
                    inkColor: ink,
                    snapshotPhase: snapshotBottomPhase
                )
            }
            .frame(width: drawerWidth)

            // Centered Consumer Copy (24pt below dual stream)
            VStack(spacing: 6) {
                Text(ControllersDrawerSpec.emptyTitle)
                    .font(.system(size: ControllersDrawerSpec.emptyTitleSize, weight: .semibold))
                    .tracking(ControllersDrawerSpec.emptyTitleTracking)
                    .foregroundStyle(ink)
                    .multilineTextAlignment(.center)

                Text(ControllersDrawerSpec.emptySubtitle)
                    .font(.system(size: ControllersDrawerSpec.emptySubtitleSize, weight: .regular))
                    .foregroundStyle(mutedInk)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.0)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 32)
            .padding(.top, ControllersDrawerSpec.copyTopSpacing)

            // Connection Symbols Row (20pt below copy)
            HStack(spacing: 12) {
                HStack(spacing: 6) {
                    ConnectionSymbolView(
                        connection: .bluetooth,
                        scale: 0.88,
                        strokeOpacity: 0.72,
                        color: ink
                    )
                    Text("Bluetooth")
                        .font(.system(size: ControllersDrawerSpec.connectionLabelSize, weight: .medium))
                        .foregroundStyle(mutedInk)
                }

                Rectangle()
                    .fill(ink.opacity(0.20))
                    .frame(width: 1, height: 12)

                HStack(spacing: 6) {
                    ConnectionSymbolView(
                        connection: .usbC,
                        scale: 0.88,
                        strokeOpacity: 0.72,
                        color: ink
                    )
                    Text("USB-C")
                        .font(.system(size: ControllersDrawerSpec.connectionLabelSize, weight: .medium))
                        .foregroundStyle(mutedInk)
                }
            }
            .padding(.top, ControllersDrawerSpec.connectionRowTopSpacing)

            Spacer(minLength: 20)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Bottom Full-Width Solid Pill CTA

    private var bottomPrimaryCTA: some View {
        Button(action: onOpenBluetoothSettings) {
            Text(ControllersDrawerSpec.bluetoothButtonLabel)
                .font(.system(size: ControllersDrawerSpec.ctaFontSize, weight: .semibold))
                .foregroundStyle(ControllersDrawerSpec.ctaInk(isDark: isDark))
                .frame(maxWidth: .infinity)
                .frame(height: ControllersDrawerSpec.ctaHeight)
                .background(
                    Capsule()
                        .fill(ControllersDrawerSpec.ctaFill(isDark: isDark))
                )
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.975))
    }
}

// MARK: - Seamless Counter-Flowing Hardware Controller Ribbon

private struct ControllerInfiniteStreamRow: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    let order: [HardwareControllerKind]
    let iconWidth: CGFloat
    let itemSpacing: CGFloat
    let rowOpacity: Double
    let cycleDuration: TimeInterval
    let reverse: Bool
    let viewportWidth: CGFloat
    let inkColor: Color
    let snapshotPhase: Double

    @State private var startDate = Date()

    private var slotWidth: CGFloat {
        NativeDualStreamMath.slotWidth(iconWidth: iconWidth, spacing: itemSpacing)
    }

    private var setWidth: CGFloat {
        NativeDualStreamMath.singleSetWidth(count: order.count, iconWidth: iconWidth, spacing: itemSpacing)
    }

    private var rowHeight: CGFloat {
        // Accommodate Joy-Con tall aspect ratio (`0.94 * iconWidth`) comfortably
        ceil(iconWidth * 0.98)
    }

    var body: some View {
        Group {
            if isSnapshot {
                let offsetX = NativeDualStreamMath.seamlessOffset(
                    phase: snapshotPhase,
                    setWidth: setWidth,
                    reverse: reverse
                )
                streamTrack(offsetX: offsetX)
            } else {
                TimelineView(.animation) { timeline in
                    let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                    let offsetX = NativeDualStreamMath.seamlessOffset(
                        elapsed: elapsed,
                        duration: cycleDuration,
                        setWidth: setWidth,
                        reverse: reverse
                    )
                    streamTrack(offsetX: offsetX)
                }
            }
        }
        .frame(width: viewportWidth, height: rowHeight, alignment: .leading)
        .clipped()
        .compositingGroup()
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.0),
                    .init(color: .black, location: NativeDualStreamMath.edgeFadeStop),
                    .init(color: .black, location: 1.0 - NativeDualStreamMath.edgeFadeStop),
                    .init(color: .clear, location: 1.0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        )
    }

    private func streamTrack(offsetX: CGFloat) -> some View {
        HStack(spacing: 0) {
            singleSet
            singleSet
        }
        .opacity(rowOpacity)
        .offset(x: offsetX)
    }

    private var singleSet: some View {
        HStack(spacing: 0) {
            ForEach(order) { kind in
                HardwareControllerIconView(kind: kind, baseWidth: iconWidth, color: inkColor)
                    .frame(width: slotWidth, height: rowHeight, alignment: .center)
            }
        }
    }
}

// MARK: - Bare Close Glyph (13x13pt, 1.85pt Round Cap)

private struct DrawerBareCloseGlyph: Shape {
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
