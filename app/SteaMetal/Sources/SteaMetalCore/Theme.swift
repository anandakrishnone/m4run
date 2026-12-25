import SwiftUI

/// Explicit appearance selection so views support both live macOS system colorScheme
/// and deterministic offscreen Dark / Light snapshot rendering.
public enum SteaMetalAppearance: String, Sendable, CaseIterable {
    case dark
    case light
}

/// Pure Flat 2D Design Tokens for SteaMetal (Obsidian Dark & Ceramic Light).
/// Zero drop shadows, zero status dots, zero boxy borders.
public struct SteaMetalTheme: Sendable, Equatable {
    public let appearance: SteaMetalAppearance

    public init(appearance: SteaMetalAppearance) {
        self.appearance = appearance
    }

    public static let dark = SteaMetalTheme(appearance: .dark)
    public static let light = SteaMetalTheme(appearance: .light)

    public var isDark: Bool { appearance == .dark }

    // MARK: - Core Surfaces & Ink

    public var canvasBackground: Color {
        isDark ? Color(hex: 0x0A0B0E) : Color(hex: 0xF5F6F9)
    }

    public var primaryInk: Color {
        isDark ? Color(hex: 0xF4F5F7) : Color(hex: 0x101217)
    }

    public var mutedInk: Color {
        isDark
            ? Color(hex: 0xF4F5F7).opacity(0.55)
            : Color(hex: 0x101217).opacity(0.54)
    }

    public var captionInk: Color {
        isDark
            ? Color(hex: 0xF4F5F7).opacity(0.42)
            : Color(hex: 0x101217).opacity(0.42)
    }

    public var placeholderInk: Color {
        isDark
            ? Color(hex: 0xF4F5F7).opacity(0.36)
            : Color(hex: 0x101217).opacity(0.38)
    }

    // MARK: - Primary CTA Solid Pill

    public var ctaBackground: Color {
        isDark ? Color(hex: 0xF4F5F7) : Color(hex: 0x101217)
    }

    public var ctaForeground: Color {
        isDark ? Color(hex: 0x0A0B0E) : Color.white
    }

    // MARK: - Architectural Hairlines & Dividers

    public var shortRule: Color {
        isDark
            ? Color(hex: 0xF4F5F7).opacity(0.22)
            : Color(hex: 0x101217).opacity(0.20)
    }

    public var hairlineTrack: Color {
        isDark ? Color.white.opacity(0.10) : Color(hex: 0x101217).opacity(0.10)
    }

    public var hairlineFill: Color {
        isDark ? Color(hex: 0xF4F5F7).opacity(0.88) : Color(hex: 0x101217)
    }

    public var hairlineWaveHighlight: Color {
        isDark ? Color(hex: 0x0A0B0E).opacity(0.42) : Color(hex: 0xF5F6F9).opacity(0.55)
    }

    public var segmentInactive: Color {
        isDark ? Color.white.opacity(0.16) : Color(hex: 0x101217).opacity(0.16)
    }

    public var segmentDone: Color {
        isDark ? Color.white.opacity(0.10) : Color(hex: 0x101217).opacity(0.10)
    }

    public var segmentCurrent: Color {
        primaryInk
    }

    // MARK: - Apple Grouped Field Surface

    public func groupedBackground(isFocused: Bool, isError: Bool) -> Color {
        if isError {
            return isDark
                ? Color(red: 1.0, green: 78.0 / 255.0, blue: 72.0 / 255.0).opacity(0.055)
                : Color(red: 217.0 / 255.0, green: 48.0 / 255.0, blue: 37.0 / 255.0).opacity(0.045)
        }
        if isDark {
            return Color.white.opacity(isFocused ? 0.075 : 0.055)
        }
        return isFocused ? Color.white : Color(hex: 0x101217).opacity(0.045)
    }

    public func groupedHairline(isFocused: Bool, isError: Bool) -> Color {
        if isError {
            return isDark
                ? Color(red: 1.0, green: 88.0 / 255.0, blue: 82.0 / 255.0).opacity(0.48)
                : Color(red: 217.0 / 255.0, green: 48.0 / 255.0, blue: 37.0 / 255.0).opacity(0.44)
        }
        if isDark {
            return Color.white.opacity(isFocused ? 0.22 : 0.06)
        }
        return Color(hex: 0x101217).opacity(isFocused ? 0.24 : 0.06)
    }

    public var groupedSeparator: Color {
        isDark ? Color.white.opacity(0.08) : Color(hex: 0x101217).opacity(0.08)
    }

    public var errorInk: Color {
        isDark ? Color(hex: 0xFF7B74) : Color(hex: 0xC5221F)
    }

    public var secondaryPillFill: Color {
        isDark ? Color.white.opacity(0.075) : Color(hex: 0x101217).opacity(0.065)
    }

    public var pillSurfaceFill: Color {
        isDark ? Color.white.opacity(0.055) : Color(hex: 0x101217).opacity(0.045)
    }

    public var pillSurfaceBorder: Color {
        isDark ? Color.white.opacity(0.09) : Color(hex: 0x101217).opacity(0.09)
    }

    public var navThumbFill: Color {
        isDark ? Color.white.opacity(0.13) : Color(hex: 0x101217).opacity(0.09)
    }

    public var softActionFill: Color {
        isDark ? Color.white.opacity(0.085) : Color(hex: 0x101217).opacity(0.065)
    }

    public var heroIconActiveFill: Color {
        isDark ? Color.white.opacity(0.22) : Color(hex: 0x101217).opacity(0.16)
    }

    public var heroIconActiveInk: Color {
        isDark ? Color.white : Color(hex: 0x101217)
    }

    public var filterToggleActiveFill: Color {
        isDark ? Color.white.opacity(0.14) : Color(hex: 0x101217)
    }

    public var filterToggleActiveInk: Color {
        Color.white
    }

    public func searchFieldFill(isFocused: Bool) -> Color {
        if isDark {
            return Color.white.opacity(isFocused ? 0.09 : 0.06)
        }
        return isFocused ? Color.white : Color(hex: 0x101217).opacity(0.05)
    }

    public func searchFieldBorder(isFocused: Bool) -> Color {
        if isDark {
            return Color.white.opacity(isFocused ? 0.26 : 0.09)
        }
        return Color(hex: 0x101217).opacity(isFocused ? 0.26 : 0.09)
    }

    public var libraryCardSelectedBorder: Color {
        isDark ? Color(hex: 0xF4F5F7, opacity: 0.88) : Color(hex: 0x101217)
    }

    // MARK: - Apple Spring Constants

    public enum Motion {
        public static let glide = Animation.spring(response: 0.48, dampingFraction: 0.88, blendDuration: 0)
        public static let carouselGlide = Animation.spring(response: 0.54, dampingFraction: 0.88, blendDuration: 0)
        public static let expand = Animation.spring(response: 0.40, dampingFraction: 0.90, blendDuration: 0)
        public static let tactile = Animation.spring(response: 0.26, dampingFraction: 0.68, blendDuration: 0)
        public static let assembly = Animation.spring(response: 0.56, dampingFraction: 0.82, blendDuration: 0)
        public static let eyeMorph = Animation.timingCurve(0.215, 0.61, 0.355, 1.0, duration: 0.40)
    }
}

// MARK: - Environment Keys

private struct SteaMetalThemeKey: EnvironmentKey {
    static let defaultValue: SteaMetalTheme = .dark
}

private struct SteaMetalSnapshotModeKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

public extension EnvironmentValues {
    var steametalTheme: SteaMetalTheme {
        get { self[SteaMetalThemeKey.self] }
        set { self[SteaMetalThemeKey.self] = newValue }
    }

    var steametalSnapshotMode: Bool {
        get { self[SteaMetalSnapshotModeKey.self] }
        set { self[SteaMetalSnapshotModeKey.self] = newValue }
    }
}

// MARK: - Flat Tactile Button Style (Zero Shadows)

public struct FlatTactileButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.97) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.90 : 1.0)
            .animation(SteaMetalTheme.Motion.tactile, value: configuration.isPressed)
    }
}

// MARK: - Flat Hairline Progress Bar (Pure 2D, Zero Glow, Zero Shadow)

public struct HairlineProgressBar: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let progress: Double
    public let isWorking: Bool
    public var height: CGFloat = 2

    public init(progress: Double, isWorking: Bool = true, height: CGFloat = 2) {
        self.progress = progress
        self.isWorking = isWorking
        self.height = height
    }

    public var body: some View {
        let clamped = max(0, min(1, progress))
        GeometryReader { proxy in
            let fullWidth = proxy.size.width
            let fillWidth = max(0, fullWidth * clamped)
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(theme.hairlineTrack)
                Capsule()
                    .fill(theme.hairlineFill)
                    .frame(width: fillWidth)
                    .overlay(alignment: .leading) {
                        if isWorking && !isSnapshot && fillWidth > 12 {
                            LivingHairlineWave(width: fillWidth, color: theme.hairlineWaveHighlight)
                        }
                    }
                    .clipShape(Capsule())
            }
        }
        .frame(height: height)
    }
}

private struct LivingHairlineWave: View {
    let width: CGFloat
    let color: Color

    var body: some View {
        TimelineView(.animation) { timeline in
            let cycle = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.9) / 1.9
            let waveW = max(16, width * 0.28)
            let xOffset = -waveW + (width + waveW * 1.4) * cycle
            LinearGradient(
                colors: [.clear, color, .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: waveW)
            .offset(x: xOffset)
        }
    }
}

// MARK: - Persistent Flat Hairline Step Indicator (Zero Dots)

public struct SpatialStepSegments: View {
    @Environment(\.steametalTheme) private var theme

    public let activeIndex: Int
    public let onSelectWelcome: (() -> Void)?
    public let onSelectSignIn: (() -> Void)?

    public init(
        activeIndex: Int,
        onSelectWelcome: (() -> Void)? = nil,
        onSelectSignIn: (() -> Void)? = nil
    ) {
        self.activeIndex = activeIndex
        self.onSelectWelcome = onSelectWelcome
        self.onSelectSignIn = onSelectSignIn
    }

    public var body: some View {
        HStack(spacing: 10) {
            segmentButton(index: 0, label: "Welcome", action: onSelectWelcome)
            segmentButton(index: 1, label: "Sign in", action: onSelectSignIn)
        }
    }

    @ViewBuilder
    private func segmentButton(index: Int, label: String, action: (() -> Void)?) -> some View {
        let isCurrent = activeIndex == index
        let isDone = activeIndex > index
        let width: CGFloat = isCurrent ? 44 : 24
        let color: Color = isCurrent ? theme.segmentCurrent : (isDone ? theme.segmentDone : theme.segmentInactive)

        if let action {
            Button(action: action) {
                Capsule()
                    .fill(color)
                    .frame(width: width, height: 2)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(label)
            .animation(SteaMetalTheme.Motion.glide, value: activeIndex)
        } else {
            Capsule()
                .fill(color)
                .frame(width: width, height: 2)
                .padding(.vertical, 6)
                .animation(SteaMetalTheme.Motion.glide, value: activeIndex)
        }
    }
}

// MARK: - Hex Color Helper

public extension Color {
    init(hex: UInt32, opacity: Double = 1.0) {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: opacity)
    }
}
