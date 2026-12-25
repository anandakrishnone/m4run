import SwiftUI

// MARK: - Locked 60fps Damped Harmonic Spring Shake

public enum SpringShakeMath {
    public static let defaultAmplitude: Double = 10.5
    public static let defaultDuration: Double = 0.540
    public static let decayRate: Double = 5.8
    public static let frequencyFactor: Double = 5.2

    /// Damped harmonic horizontal displacement for normalized progress `u` in [0, 1].
    /// Matches `amp * exp(-5.8 * u) * sin(u * pi * 5.2)`.
    public static func offset(progress u: Double, amplitude: Double = defaultAmplitude) -> Double {
        guard u > 0.0 && u < 1.0 else { return 0.0 }
        let decay = exp(-decayRate * u)
        return amplitude * decay * sin(u * .pi * frequencyFactor)
    }
}

public struct SpringShakeEffect: GeometryEffect {
    public var progress: CGFloat
    public var amplitude: CGFloat

    public var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    public init(progress: CGFloat, amplitude: CGFloat = CGFloat(SpringShakeMath.defaultAmplitude)) {
        self.progress = progress
        self.amplitude = amplitude
    }

    public func effectValue(size: CGSize) -> ProjectionTransform {
        let dx = SpringShakeMath.offset(progress: Double(progress), amplitude: Double(amplitude))
        return ProjectionTransform(CGAffineTransform(translationX: CGFloat(dx), y: 0))
    }
}

// MARK: - Deterministic PRNG for Reproducible Particle Sampling

public struct SplitMix64: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    public mutating func nextUInt64() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    public mutating func nextUnit() -> Double {
        let bits = nextUInt64() >> 11
        return Double(bits) / Double(1 << 53)
    }
}

// MARK: - Ring Draw Checkmark + Thugalgal 80-Particle Dissolve

public enum ThugalgalParticleSource: Sendable, Equatable {
    case ring
    case checkmark
}

public struct ThugalgalParticle: Sendable, Equatable {
    public let source: ThugalgalParticleSource
    public let x0: Double
    public let y0: Double
    public let vx0: Double
    public let vy0: Double
    public let radius0: Double
    public let alpha0: Double
    public let delayMs: Double
    public let lifeMs: Double
    public let wobblePhase: Double
    public let wobbleSpeed: Double
}

public struct RenderedParticle: Sendable, Equatable {
    public let x: Double
    public let y: Double
    public let radius: Double
    public let alpha: Double
}

public enum ThugalgalSimulation {
    public static let canvasWidth: Double = 112
    public static let canvasHeight: Double = 88
    public static let ringCenterX: Double = 72 // W - 28 - 12
    public static let ringCenterY: Double = 59 // H - 14 - 15
    public static let ringRadius: Double = 10.2
    public static let ringParticleCount = 48
    public static let checkmarkSegmentACount = 12
    public static let checkmarkSegmentBCount = 20
    public static let totalParticleCount = ringParticleCount + checkmarkSegmentACount + checkmarkSegmentBCount

    /// Samples exactly 80 fine monochrome micro-particles directly off the 24pt ring
    /// (48 particles) and checkmark geometry (12 + 20 particles).
    public static func sampleParticles(seed: UInt64 = 0x57EA_3E7A_1001) -> [ThugalgalParticle] {
        var rng = SplitMix64(seed: seed)
        var particles: [ThugalgalParticle] = []
        particles.reserveCapacity(totalParticleCount)

        let cx = ringCenterX
        let cy = ringCenterY

        // 1. 48 fine dust particles around the r = 10.2 ring circumference
        for i in 0..<ringParticleCount {
            let baseAng = (Double(i) / Double(ringParticleCount)) * .pi * 2.0
            let ang = baseAng + (rng.nextUnit() - 0.5) * 0.08
            let rad = ringRadius + (rng.nextUnit() - 0.5) * 1.1
            let px = cx + cos(ang) * rad
            let py = cy + sin(ang) * rad
            let waveDelay = max(0.0, ((cx + 12.0 - px) * 4.5) + rng.nextUnit() * 110.0)

            particles.append(
                ThugalgalParticle(
                    source: .ring,
                    x0: px,
                    y0: py,
                    vx0: 0.35 + rng.nextUnit() * 1.15,
                    vy0: -(0.22 + rng.nextUnit() * 0.95),
                    radius0: 0.72 + rng.nextUnit() * 0.75,
                    alpha0: 0.42 + rng.nextUnit() * 0.34,
                    delayMs: waveDelay,
                    lifeMs: 620.0 + rng.nextUnit() * 440.0,
                    wobblePhase: rng.nextUnit() * .pi * 2.0,
                    wobbleSpeed: 0.008 + rng.nextUnit() * 0.01
                )
            )
        }

        // 2. 32 brighter grains sampled along the two checkmark segments
        // Segment A: (7.5, 12.3) to (10.6, 15.4)  |  Segment B: (10.6, 15.4) to (16.8, 9.2)
        let segments: [(Double, Double, Double, Double, Int)] = [
            (7.5, 12.3, 10.6, 15.4, checkmarkSegmentACount),
            (10.6, 15.4, 16.8, 9.2, checkmarkSegmentBCount)
        ]

        for (x1, y1, x2, y2, count) in segments {
            for i in 0..<count {
                let u = Double(i) / Double(max(1, count - 1))
                let px = (cx - 12.0) + x1 + (x2 - x1) * u + (rng.nextUnit() - 0.5) * 0.8
                let py = (cy - 12.0) + y1 + (y2 - y1) * u + (rng.nextUnit() - 0.5) * 0.8
                let waveDelay = max(0.0, ((cx + 12.0 - px) * 5.0) + rng.nextUnit() * 90.0)

                particles.append(
                    ThugalgalParticle(
                        source: .checkmark,
                        x0: px,
                        y0: py,
                        vx0: 0.42 + rng.nextUnit() * 1.30,
                        vy0: -(0.30 + rng.nextUnit() * 1.10),
                        radius0: 0.85 + rng.nextUnit() * 0.85,
                        alpha0: 0.82 + rng.nextUnit() * 0.18,
                        delayMs: waveDelay,
                        lifeMs: 660.0 + rng.nextUnit() * 460.0,
                        wobblePhase: rng.nextUnit() * .pi * 2.0,
                        wobbleSpeed: 0.009 + rng.nextUnit() * 0.01
                    )
                )
            }
        }

        return particles
    }

    /// Evaluates a single particle's exact visual state at `elapsedMs`.
    /// Returns `nil` once the particle has faded out past its lifetime.
    public static func evaluate(_ p: ThugalgalParticle, at elapsedMs: Double) -> RenderedParticle? {
        if elapsedMs < p.delayMs {
            return RenderedParticle(x: p.x0, y: p.y0, radius: p.radius0, alpha: p.alpha0)
        }
        let age = elapsedMs - p.delayMs
        if age >= p.lifeMs {
            return nil
        }

        let prog = age / p.lifeMs
        let frames = age / 16.67

        // Exact closed-form integral of per-frame velocity damping (0.985x, 0.988y) + breeze curl
        let dxDrift = p.vx0 * ((1.0 - pow(0.985, frames)) / (1.0 - 0.985))
        let dyDrift = p.vy0 * ((1.0 - pow(0.988, frames)) / (1.0 - 0.988))

        let curlX = ((-cos(age * p.wobbleSpeed + p.wobblePhase) + cos(p.wobblePhase)) / p.wobbleSpeed) * (0.18 / 16.67)
        let curlY = ((sin(age * p.wobbleSpeed + p.wobblePhase) - sin(p.wobblePhase)) / p.wobbleSpeed) * (0.14 / 16.67)

        let fade = pow(1.0 - prog, 1.55)
        let radius = p.radius0 * (1.0 - prog * 0.65)
        let alpha = p.alpha0 * fade

        guard radius > 0.12 && fade > 0.01 else { return nil }
        return RenderedParticle(
            x: p.x0 + dxDrift + curlX,
            y: p.y0 + dyDrift + curlY,
            radius: radius,
            alpha: alpha
        )
    }

    public static func maxDurationMs(for particles: [ThugalgalParticle]) -> Double {
        particles.map { $0.delayMs + $0.lifeMs }.max() ?? 1300.0
    }
}

/// Crisp 24x24 Ring Draw checkmark vector (draws ring then inner tick).
public struct RingDrawCheckmarkView: View {
    public let ringProgress: CGFloat
    public let tickProgress: CGFloat
    public let color: Color

    public init(ringProgress: CGFloat, tickProgress: CGFloat, color: Color) {
        self.ringProgress = ringProgress
        self.tickProgress = tickProgress
        self.color = color
    }

    public var body: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: max(0, min(1, ringProgress)))
                .stroke(
                    color.opacity(0.34),
                    style: StrokeStyle(lineWidth: 1.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 20.4, height: 20.4)

            CheckmarkShape()
                .trim(from: 0, to: max(0, min(1, tickProgress)))
                .stroke(
                    color,
                    style: StrokeStyle(lineWidth: 1.9, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 24, height: 24)
        }
        .frame(width: 24, height: 24)
    }
}

private struct CheckmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 7.5 * sx, y: 12.3 * sy))
        path.addLine(to: CGPoint(x: 10.6 * sx, y: 15.4 * sy))
        path.addLine(to: CGPoint(x: 16.8 * sx, y: 9.2 * sy))
        return path
    }
}

/// Retina Canvas rendering the 80-particle Thugalgal stardust dissolve.
/// Pass `fixedElapsedMs` for deterministic snapshot captures; leave nil for live 60fps playback.
public struct ThugalgalCanvasView: View {
    @Environment(\.steametalTheme) private var theme

    public let particles: [ThugalgalParticle]
    public let startTime: Date?
    public let fixedElapsedMs: Double?
    public let onFinished: (() -> Void)?

    public init(
        particles: [ThugalgalParticle] = ThugalgalSimulation.sampleParticles(),
        startTime: Date? = nil,
        fixedElapsedMs: Double? = nil,
        onFinished: (() -> Void)? = nil
    ) {
        self.particles = particles
        self.startTime = startTime
        self.fixedElapsedMs = fixedElapsedMs
        self.onFinished = onFinished
    }

    public var body: some View {
        if let fixedElapsedMs {
            renderCanvas(elapsedMs: fixedElapsedMs)
        } else if let startTime {
            TimelineView(.animation) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(startTime) * 1000.0)
                renderCanvas(elapsedMs: elapsed)
            }
        } else {
            Color.clear
                .frame(width: ThugalgalSimulation.canvasWidth, height: ThugalgalSimulation.canvasHeight)
        }
    }

    private func renderCanvas(elapsedMs: Double) -> some View {
        let ink = theme.primaryInk
        return Canvas { context, _ in
            for particle in particles {
                guard let state = ThugalgalSimulation.evaluate(particle, at: elapsedMs) else {
                    continue
                }
                let rect = CGRect(
                    x: state.x - state.radius,
                    y: state.y - state.radius,
                    width: state.radius * 2.0,
                    height: state.radius * 2.0
                )
                context.fill(Path(ellipseIn: rect), with: .color(ink.opacity(state.alpha)))
            }
        }
        .frame(width: ThugalgalSimulation.canvasWidth, height: ThugalgalSimulation.canvasHeight)
        .allowsHitTesting(false)
    }
}
