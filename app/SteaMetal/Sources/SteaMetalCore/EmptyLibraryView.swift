import SwiftUI

// MARK: - Locked 0-Games Empty Library Specification (Crosshair + Satin Ribbon + Orbit Ring)

/// Canonical geometry, gradient stops, and motion tokens for the locked 0-Games Empty Library state
/// (Pure Flat 2D, zero drop shadows).
public enum EmptyLibrarySpec {
    public static let orbitDiameter: CGFloat = 148.0
    public static let orbitBorderWidth: CGFloat = 1.0
    public static let orbitHoverScale: CGFloat = 1.05

    public static let bubbleDiameter: CGFloat = 112.0
    public static let bubbleBorderWidth: CGFloat = 1.0
    public static let bubbleHoverScale: CGFloat = 1.035
    public static let bubblePressScale: CGFloat = 0.95

    public static let plusFrameSize: CGFloat = 42.0
    public static let plusHoverScale: CGFloat = 1.06
    public static let plusBarThickness: CGFloat = (3.6 / 64.0) * 42.0
    public static let plusBarLength: CGFloat = (48.0 / 64.0) * 42.0

    public static let headingSpacingBelowVessel: CGFloat = 32.0
    public static let headingFontSize: CGFloat = 28.0
    public static let headingTracking: CGFloat = -0.9
    public static let headingLineSpacing: CGFloat = 6.0

    public static let syncSpacingBelowHeading: CGFloat = 24.0
    public static let syncFontSize: CGFloat = 12.5
    public static let syncIconSize: CGFloat = 12.5
    public static let syncBaseOpacity: Double = 0.70

    /// Exact 132-degree diagonal Satin Ribbon gradient endpoints.
    public static let ribbonStartPoint = UnitPoint(x: 0.16, y: 0.08)
    public static let ribbonEndPoint = UnitPoint(x: 0.84, y: 0.92)

    public static let darkRibbonStops: [(location: CGFloat, hex: UInt32)] = [
        (0.00, 0xCFD7E4),
        (0.35, 0xFFFFFF),
        (0.54, 0xF5F7FB),
        (1.00, 0xA8B4C7)
    ]

    public static let lightRibbonStops: [(location: CGFloat, hex: UInt32)] = [
        (0.00, 0xE0E5F0),
        (0.38, 0xFFFFFF),
        (0.58, 0xF8F9FC),
        (1.00, 0xC9D2E2)
    ]

    public static func ribbonGradient(isDark: Bool) -> LinearGradient {
        let stops = (isDark ? darkRibbonStops : lightRibbonStops).map {
            Gradient.Stop(color: Color(hex: $0.hex), location: $0.location)
        }
        return LinearGradient(
            stops: stops,
            startPoint: ribbonStartPoint,
            endPoint: ribbonEndPoint
        )
    }

    public static func orbitStrokeColor(isDark: Bool, isHovered: Bool) -> Color {
        let opacity = isHovered ? 0.28 : 0.14
        if isDark {
            return Color.white.opacity(opacity)
        }
        return Color(red: 16.0 / 255.0, green: 18.0 / 255.0, blue: 23.0 / 255.0).opacity(opacity)
    }

    public static func bubbleBorderColor(isDark: Bool) -> Color {
        if isDark {
            return Color.white.opacity(0.28)
        }
        return Color(red: 16.0 / 255.0, green: 18.0 / 255.0, blue: 23.0 / 255.0).opacity(0.11)
    }

    public static func plusInkColor(isDark: Bool) -> Color {
        isDark ? Color(hex: 0x0A0B0E) : Color(hex: 0x101217)
    }

    public static func syncLabel(isSyncing: Bool) -> String {
        isSyncing ? "Syncing..." : "Sync library"
    }
}

// MARK: - Locked 0-Games Empty Library View

/// Production-locked 0-Games Empty Library state:
/// - `148x148` outer Orbit hairline ring (`1pt` stroke)
/// - `112x112` Satin Ribbon luminous silk bubble (132-degree diagonal gradient, zero drop shadow)
/// - Slender rounded `+` capsule crosshair (`42x42` frame, `2.36pt x 31.5pt` bars)
/// - Two-tone quiet editorial heading (`No games yet.` / `Browse Steam to add your first.`)
/// - Quiet inline `Sync library` action with smooth refresh arc rotation while syncing
public struct EmptyLibraryView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let isSyncing: Bool
    public let onBrowseSteam: () -> Void
    public let onSyncLibrary: () -> Void

    @State private var isVesselHovered = false
    @State private var isSubtitleHovered = false
    @State private var isSyncHovered = false
    @State private var spinDegrees: Double = 0

    public init(
        isSyncing: Bool = false,
        onBrowseSteam: @escaping () -> Void = {},
        onSyncLibrary: @escaping () -> Void = {}
    ) {
        self.isSyncing = isSyncing
        self.onBrowseSteam = onBrowseSteam
        self.onSyncLibrary = onSyncLibrary
    }

    public var body: some View {
        VStack(spacing: 0) {
            crosshairVesselButton

            editorialHeading
                .padding(.top, EmptyLibrarySpec.headingSpacingBelowVessel)

            syncLibraryButton
                .padding(.top, EmptyLibrarySpec.syncSpacingBelowHeading)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 36)
        .onChange(of: isSyncing) { _, syncing in
            updateSyncSpin(syncing)
        }
        .onAppear {
            if isSyncing {
                updateSyncSpin(true)
            }
        }
    }

    // MARK: - Interactive Crosshair '+' Vessel (148x148 Orbit Ring + 112x112 Satin Ribbon Bubble)

    private var crosshairVesselButton: some View {
        Button(action: onBrowseSteam) {
            Color.clear
                .frame(width: EmptyLibrarySpec.orbitDiameter, height: EmptyLibrarySpec.orbitDiameter)
        }
        .buttonStyle(
            CrosshairVesselButtonStyle(
                isDark: theme.isDark,
                isHovered: isVesselHovered,
                isSnapshot: isSnapshot
            )
        )
        .onHover { hovering in
            guard !isSnapshot else { return }
            withAnimation(SteaMetalTheme.Motion.glide) {
                isVesselHovered = hovering
            }
        }
        .accessibilityLabel("Browse Steam to add your first game")
    }

    // MARK: - Two-Tone Quiet Editorial Heading

    private var editorialHeading: some View {
        VStack(spacing: EmptyLibrarySpec.headingLineSpacing) {
            Text("No games yet.")
                .font(.system(size: EmptyLibrarySpec.headingFontSize, weight: .medium))
                .tracking(EmptyLibrarySpec.headingTracking)
                .foregroundStyle(theme.primaryInk)

            Button(action: onBrowseSteam) {
                Text("Browse Steam to add your first.")
                    .font(.system(size: EmptyLibrarySpec.headingFontSize, weight: .medium))
                    .tracking(EmptyLibrarySpec.headingTracking)
                    .foregroundStyle(isSubtitleHovered ? theme.primaryInk : theme.mutedInk)
            }
            .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.98))
            .onHover { hovering in
                guard !isSnapshot else { return }
                withAnimation(.easeInOut(duration: 0.20)) {
                    isSubtitleHovered = hovering
                }
            }
        }
        .multilineTextAlignment(.center)
    }

    // MARK: - Quiet Inline Sync Action

    private var syncLibraryButton: some View {
        Button(action: onSyncLibrary) {
            HStack(spacing: 6) {
                EmptySyncRefreshGlyph()
                    .frame(width: EmptyLibrarySpec.syncIconSize, height: EmptyLibrarySpec.syncIconSize)
                    .rotationEffect(.degrees(spinDegrees))
                Text(EmptyLibrarySpec.syncLabel(isSyncing: isSyncing))
                    .font(.system(size: EmptyLibrarySpec.syncFontSize, weight: .medium))
            }
            .foregroundStyle(theme.mutedInk)
            .opacity(isSyncHovered || isSyncing ? 1.0 : EmptyLibrarySpec.syncBaseOpacity)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
        .onHover { hovering in
            guard !isSnapshot else { return }
            withAnimation(.easeInOut(duration: 0.20)) {
                isSyncHovered = hovering
            }
        }
        .accessibilityLabel(EmptyLibrarySpec.syncLabel(isSyncing: isSyncing))
    }

    private func updateSyncSpin(_ syncing: Bool) {
        guard !isSnapshot else { return }
        if syncing {
            spinDegrees = 0
            withAnimation(.linear(duration: 0.78).repeatForever(autoreverses: false)) {
                spinDegrees = 360
            }
        } else {
            withAnimation(.easeOut(duration: 0.22)) {
                spinDegrees = 0
            }
        }
    }
}

// MARK: - Crosshair Vessel ButtonStyle (Zero Drop Shadow, Pure Flat 2D)

private struct CrosshairVesselButtonStyle: ButtonStyle {
    let isDark: Bool
    let isHovered: Bool
    let isSnapshot: Bool

    func makeBody(configuration: Configuration) -> some View {
        let bubbleScale: CGFloat = configuration.isPressed
            ? EmptyLibrarySpec.bubblePressScale
            : (isHovered ? EmptyLibrarySpec.bubbleHoverScale : 1.0)
        let orbitScale: CGFloat = isHovered ? EmptyLibrarySpec.orbitHoverScale : 1.0
        let plusScale: CGFloat = isHovered ? EmptyLibrarySpec.plusHoverScale : 1.0

        ZStack {
            // 148x148 Outer Orbit Hairline Ring (1pt stroke)
            Circle()
                .strokeBorder(
                    EmptyLibrarySpec.orbitStrokeColor(isDark: isDark, isHovered: isHovered),
                    lineWidth: EmptyLibrarySpec.orbitBorderWidth
                )
                .frame(width: EmptyLibrarySpec.orbitDiameter, height: EmptyLibrarySpec.orbitDiameter)
                .scaleEffect(orbitScale)

            // 112x112 Inner Satin Ribbon Bubble (132-degree diagonal silk gradient, zero drop shadow)
            ZStack {
                Circle()
                    .fill(EmptyLibrarySpec.ribbonGradient(isDark: isDark))
                    .overlay(
                        Circle()
                            .strokeBorder(
                                EmptyLibrarySpec.bubbleBorderColor(isDark: isDark),
                                lineWidth: EmptyLibrarySpec.bubbleBorderWidth
                            )
                    )

                // 42x42 Slender Rounded '+' Crosshair (2.36pt x 31.5pt intersecting capsules)
                ZStack {
                    Capsule()
                        .fill(EmptyLibrarySpec.plusInkColor(isDark: isDark))
                        .frame(
                            width: EmptyLibrarySpec.plusBarThickness,
                            height: EmptyLibrarySpec.plusBarLength
                        )
                    Capsule()
                        .fill(EmptyLibrarySpec.plusInkColor(isDark: isDark))
                        .frame(
                            width: EmptyLibrarySpec.plusBarLength,
                            height: EmptyLibrarySpec.plusBarThickness
                        )
                }
                .frame(width: EmptyLibrarySpec.plusFrameSize, height: EmptyLibrarySpec.plusFrameSize)
                .scaleEffect(plusScale)
            }
            .frame(width: EmptyLibrarySpec.bubbleDiameter, height: EmptyLibrarySpec.bubbleDiameter)
            .scaleEffect(bubbleScale)
        }
        .frame(width: EmptyLibrarySpec.orbitDiameter, height: EmptyLibrarySpec.orbitDiameter)
        .contentShape(Circle())
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: isHovered)
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.tactile, value: configuration.isPressed)
    }
}

// MARK: - Crisp 12.5pt Refresh Arc Vector (`viewBox 0 0 24 24`)

private struct EmptySyncRefreshGlyph: View {
    private static let arcPath: Path = SVGPathParser.parse("M20 12a8 8 0 1 1-2.34-5.66")
    private static let headPath: Path = SVGPathParser.parse("M20 4.5V9.5H15")

    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let scale = min(sx, sy)
            context.scaleBy(x: sx, y: sy)

            context.stroke(
                Self.arcPath,
                with: .foreground,
                style: StrokeStyle(lineWidth: 1.8 * (scale == 0 ? 1 : 1), lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                Self.headPath,
                with: .foreground,
                style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)
            )
        }
    }
}
