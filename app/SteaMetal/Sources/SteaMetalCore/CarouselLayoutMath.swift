import SwiftUI

// MARK: - Locked Deep Cast Front-Card Elevation Specification

/// Single shadow layer translating CSS `box-shadow: dx dy blur spread rgba(...)`
/// into exact native SwiftUI geometry (inset caster by |spread|, Gaussian sigma = blur / 2).
public struct DeepCastShadowLayer: Sendable, Equatable {
    public let offsetX: CGFloat
    public let offsetY: CGFloat
    public let cssBlurRadius: CGFloat
    public let spread: CGFloat
    public let red: Double
    public let green: Double
    public let blue: Double
    public let opacity: Double

    public init(
        offsetX: CGFloat,
        offsetY: CGFloat,
        cssBlurRadius: CGFloat,
        spread: CGFloat,
        red: Double,
        green: Double,
        blue: Double,
        opacity: Double
    ) {
        self.offsetX = offsetX
        self.offsetY = offsetY
        self.cssBlurRadius = cssBlurRadius
        self.spread = spread
        self.red = red
        self.green = green
        self.blue = blue
        self.opacity = opacity
    }

    /// CoreGraphics / SwiftUI shadow radius corresponds to half the CSS blur-radius.
    public var shadowRadius: CGFloat {
        cssBlurRadius * 0.5
    }

    /// Negative CSS spread shrinks the shadow-casting rounded rectangle strictly inside the card.
    public var insetAmount: CGFloat {
        max(0, -spread)
    }

    public var color: Color {
        Color(red: red, green: green, blue: blue).opacity(opacity)
    }
}

/// Canonical locked Deep Cast elevation tokens (Theatrical PlayStation Z-Projection
/// overhanging recessed Soft Focus side cards in Obsidian Dark and Ceramic Light).
public enum DeepCastElevation {
    public static let cornerRadius: CGFloat = 28.0
    public static let activeBorderWidth: CGFloat = 1.5

    /// Locked Deep Cast shadow stack for Obsidian Dark (`#0a0b0e`).
    public static let darkLayers: [DeepCastShadowLayer] = [
        DeepCastShadowLayer(offsetX: 0, offsetY: 14, cssBlurRadius: 32, spread: -4, red: 0, green: 0, blue: 0, opacity: 0.86),
        DeepCastShadowLayer(offsetX: 0, offsetY: 38, cssBlurRadius: 74, spread: -8, red: 0, green: 0, blue: 0, opacity: 0.96),
        DeepCastShadowLayer(offsetX: -28, offsetY: 10, cssBlurRadius: 48, spread: -6, red: 0, green: 0, blue: 0, opacity: 0.84),
        DeepCastShadowLayer(offsetX: 28, offsetY: 10, cssBlurRadius: 48, spread: -6, red: 0, green: 0, blue: 0, opacity: 0.84)
    ]

    /// Locked Deep Cast shadow stack for Ceramic Light (`#f5f6f9`).
    public static let lightLayers: [DeepCastShadowLayer] = [
        DeepCastShadowLayer(offsetX: 0, offsetY: 12, cssBlurRadius: 26, spread: -4, red: 10.0 / 255.0, green: 14.0 / 255.0, blue: 24.0 / 255.0, opacity: 0.30),
        DeepCastShadowLayer(offsetX: 0, offsetY: 38, cssBlurRadius: 68, spread: -10, red: 10.0 / 255.0, green: 14.0 / 255.0, blue: 24.0 / 255.0, opacity: 0.44),
        DeepCastShadowLayer(offsetX: -24, offsetY: 8, cssBlurRadius: 38, spread: -8, red: 10.0 / 255.0, green: 14.0 / 255.0, blue: 24.0 / 255.0, opacity: 0.28),
        DeepCastShadowLayer(offsetX: 24, offsetY: 8, cssBlurRadius: 38, spread: -8, red: 10.0 / 255.0, green: 14.0 / 255.0, blue: 24.0 / 255.0, opacity: 0.28)
    ]

    public static func layers(isDark: Bool) -> [DeepCastShadowLayer] {
        isDark ? darkLayers : lightLayers
    }

    public static func activeBorderColor(isDark: Bool) -> Color {
        isDark
            ? Color(hex: 0xF4F5F7, opacity: 0.18)
            : Color(hex: 0x101217, opacity: 0.10)
    }

    public static func topSpecularRimColor(isDark: Bool) -> Color {
        Color.white.opacity(isDark ? 0.24 : 0.42)
    }
}

// MARK: - Adaptive Count Step Outcome & Chrome State

/// Result of attempting to step the carousel left or right under adaptive count physics.
public struct CarouselStepOutcome: Sendable, Equatable {
    public let nextIndex: Int
    public let hitBoundary: Bool
    /// Tactile 14pt horizontal rubber-band nudge opposite the blocked step direction.
    public let bounceOffsetX: CGFloat

    public init(nextIndex: Int, hitBoundary: Bool, bounceOffsetX: CGFloat) {
        self.nextIndex = nextIndex
        self.hitBoundary = hitBoundary
        self.bounceOffsetX = bounceOffsetX
    }
}

/// Deterministic visibility and dimming state for step arrows and bottom progress segments.
public struct CarouselStepButtonState: Sendable, Equatable {
    public let showStepButtons: Bool
    public let isPreviousDimmed: Bool
    public let isNextDimmed: Bool
    public let showProgressSegments: Bool

    public var canStepPrevious: Bool {
        showStepButtons && !isPreviousDimmed
    }

    public var canStepNext: Bool {
        showStepButtons && !isNextDimmed
    }

    public init(
        showStepButtons: Bool,
        isPreviousDimmed: Bool,
        isNextDimmed: Bool,
        showProgressSegments: Bool
    ) {
        self.showStepButtons = showStepButtons
        self.isPreviousDimmed = isPreviousDimmed
        self.isNextDimmed = isNextDimmed
        self.showProgressSegments = showProgressSegments
    }
}

// MARK: - Center Stage + Soft Focus Carousel Geometry

public struct CarouselCardLayout: Sendable, Equatable {
    public let index: Int
    public let signedDistance: Int
    public let absDistance: Int
    public let offsetX: CGFloat
    public let offsetY: CGFloat
    public let scale: CGFloat
    public let opacity: Double
    public let zIndex: Double
    public let blurRadius: CGFloat
    public let brightnessMultiplier: Double
    public let saturation: Double
    public let veilOpacity: Double
    public let hoverVeilOpacity: Double
    public let isActive: Bool
    public let isInteractive: Bool
    public let suppressTransition: Bool

    public var isLeftFlank: Bool {
        signedDistance < 0
    }
}

/// Pure mathematical layout engine for the locked Center Stage + Soft Focus Carousel.
/// Adapts across library count regimes:
/// - `count == 1`: single centered Deep Cast hero card
/// - `2 <= count <= 4`: bounded linear Soft Focus deck with 14pt boundary rubber-band nudge
/// - `count >= 5`: infinite circular wrap deck
public enum CarouselLayoutEngine {
    public static let circularThreshold: Int = 5
    public static let boundaryBounceDistance: CGFloat = 14.0
    public static let dimmedStepOpacity: Double = 0.24
    public static let referenceViewportWidth: CGFloat = 1220.0
    public static let minScaleFactor: CGFloat = 0.62
    public static let maxScaleFactor: CGFloat = 1.0
    public static let maxCardWidth: CGFloat = 532.0
    public static let maxCardHeight: CGFloat = 298.0
    public static let cardWidthRatio: CGFloat = 0.76
    public static let cardHeightRatio: CGFloat = 0.42
    public static let verticalAnchorRatio: CGFloat = 0.44
    public static let edgeFadeStop: CGFloat = 0.09
    public static let wheelThrottleMs: Double = 210.0
    public static let wheelThreshold: CGFloat = 12.0

    /// Returns true only when the deck has 5 or more games and supports infinite circular wrap.
    public static func isCircular(count: Int) -> Bool {
        count >= circularThreshold
    }

    /// Adaptive signed slot distance:
    /// - `count <= 4`: strictly linear `index - activeIndex` (zero fake wrap)
    /// - `count >= 5`: shortest circular distance wrapped into `[-count/2, count/2]`
    public static func signedDistance(index: Int, activeIndex: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        var d = index - activeIndex
        if isCircular(count: count) {
            let half = Double(count) / 2.0
            if Double(d) > half { d -= count }
            if Double(d) < -half { d += count }
        }
        return d
    }

    /// Circular wrapped distance helper (preserved for circular deck tests and 5+ games).
    public static func circularDistance(index: Int, activeIndex: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        let half = Double(count) / 2.0
        var d = index - activeIndex
        if Double(d) > half { d -= count }
        if Double(d) < -half { d += count }
        return d
    }

    /// Resolves a left/right step respecting bounded linear clamping (`2...4`) vs circular wrap (`5+`).
    public static func resolveStep(current: Int, delta: Int, count: Int) -> CarouselStepOutcome {
        guard count > 0 else {
            return CarouselStepOutcome(nextIndex: 0, hitBoundary: false, bounceOffsetX: 0)
        }
        let clamped = max(0, min(count - 1, current))
        guard count >= 2, delta != 0 else {
            return CarouselStepOutcome(nextIndex: clamped, hitBoundary: false, bounceOffsetX: 0)
        }

        if !isCircular(count: count) {
            let candidate = clamped + delta
            if candidate < 0 || candidate >= count {
                let bounce: CGFloat = delta > 0 ? -boundaryBounceDistance : boundaryBounceDistance
                return CarouselStepOutcome(nextIndex: clamped, hitBoundary: true, bounceOffsetX: bounce)
            }
            return CarouselStepOutcome(nextIndex: candidate, hitBoundary: false, bounceOffsetX: 0)
        }

        let next = ((clamped + delta) % count + count) % count
        return CarouselStepOutcome(nextIndex: next, hitBoundary: false, bounceOffsetX: 0)
    }

    public static func stepIndex(current: Int, delta: Int, count: Int) -> Int {
        resolveStep(current: current, delta: delta, count: count).nextIndex
    }

    /// Returns adaptive step button visibility, dimming, and bottom hairline segment visibility.
    public static func stepButtonState(activeIndex: Int, count: Int) -> CarouselStepButtonState {
        let showSteps = count >= 2
        let isBounded = count >= 2 && !isCircular(count: count)
        let clamped = count > 0 ? max(0, min(count - 1, activeIndex)) : 0
        return CarouselStepButtonState(
            showStepButtons: showSteps,
            isPreviousDimmed: isBounded && clamped == 0,
            isNextDimmed: isBounded && clamped == count - 1,
            showProgressSegments: count >= 2
        )
    }

    /// Header `All Games` button is hidden while already in All Games or when library is empty.
    public static func shouldShowAllGamesButton(isAllGamesOpen: Bool, gameCount: Int) -> Bool {
        !isAllGamesOpen && gameCount > 0
    }

    public static func viewportScale(for viewportWidth: CGFloat) -> CGFloat {
        let ratio = viewportWidth / referenceViewportWidth
        return min(maxScaleFactor, max(minScaleFactor, ratio))
    }

    public static func cardSize(for viewportWidth: CGFloat) -> CGSize {
        let safeW = max(200.0, viewportWidth)
        return CGSize(
            width: min(maxCardWidth, safeW * cardWidthRatio),
            height: min(maxCardHeight, safeW * cardHeightRatio)
        )
    }

    public static func stageHeight(for viewportWidth: CGFloat) -> CGFloat {
        viewportWidth >= 640.0 ? 404.0 : 364.0
    }

    public static func layout(
        index: Int,
        activeIndex: Int,
        count: Int,
        viewportWidth: CGFloat,
        isDark: Bool
    ) -> CarouselCardLayout {
        let circular = isCircular(count: count)
        let d = signedDistance(index: index, activeIndex: activeIndex, count: count)
        let absD = abs(d)
        let sign: CGFloat = d < 0 ? -1.0 : 1.0
        let k = viewportScale(for: viewportWidth)

        let tx: CGFloat
        let ty: CGFloat
        let scale: CGFloat
        let opacity: Double
        let zIndex: Double
        let blurRadius: CGFloat
        let brightnessMultiplier: Double
        let saturation: Double
        let veilOpacity: Double

        switch absD {
        case 0:
            tx = 0
            ty = -4
            scale = 1.0
            opacity = 1.0
            zIndex = 30
            blurRadius = 0
            brightnessMultiplier = 1.0
            saturation = 1.0
            veilOpacity = 0.0
        case 1:
            tx = sign * 330.0 * k
            ty = 4
            scale = 0.84
            opacity = 1.0
            zIndex = 20
            blurRadius = 1.8
            brightnessMultiplier = 0.74
            saturation = 0.84
            veilOpacity = isDark ? 0.86 : 0.62
        case 2:
            tx = sign * 552.0 * k
            ty = 7
            scale = 0.68
            opacity = 0.80
            zIndex = 10
            blurRadius = 4.2
            brightnessMultiplier = 0.48
            saturation = 0.68
            veilOpacity = isDark ? 0.96 : 0.78
        default:
            tx = sign * 728.0 * k
            ty = 10
            scale = 0.52
            opacity = 0.0
            zIndex = 1
            blurRadius = 4.2
            brightnessMultiplier = 0.48
            saturation = 0.68
            veilOpacity = isDark ? 0.96 : 0.78
        }

        return CarouselCardLayout(
            index: index,
            signedDistance: d,
            absDistance: absD,
            offsetX: tx,
            offsetY: ty,
            scale: scale,
            opacity: opacity,
            zIndex: zIndex,
            blurRadius: blurRadius,
            brightnessMultiplier: brightnessMultiplier,
            saturation: saturation,
            veilOpacity: veilOpacity,
            hoverVeilOpacity: 0.52,
            isActive: absD == 0,
            isInteractive: absD <= 2,
            suppressTransition: circular && absD >= 4
        )
    }
}
