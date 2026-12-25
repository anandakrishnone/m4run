import Foundation
import Observation

// MARK: - Live Process Stages (Zero Numbering)

public enum SetupProcessStage: String, Sendable, Equatable, CaseIterable {
    case creatingPrefix = "Creating Metal prefix"
    case initializingGraphics = "Initializing Metal graphics"
    case applyingTuning = "Applying system tuning"
    case mappingController = "Mapping controller input"
    case linkingLibrary = "Linking Steam library"
    case almostThere = "Almost there."

    public var groupIndex: Int {
        switch self {
        case .creatingPrefix, .initializingGraphics, .applyingTuning:
            return 0
        case .mappingController:
            return 1
        case .linkingLibrary:
            return 2
        case .almostThere:
            return 3
        }
    }

    public static func forProgress(_ percent: Double, isDone: Bool) -> SetupProcessStage {
        if isDone || percent >= 100.0 {
            return .almostThere
        }
        if percent < 34.0 {
            return .creatingPrefix
        }
        if percent < 62.0 {
            return .initializingGraphics
        }
        if percent < 78.0 {
            return .applyingTuning
        }
        if percent < 92.0 {
            return .mappingController
        }
        return .linkingLibrary
    }
}

// MARK: - Real M4 17.1s Asymptotic Setup Curve

public struct SetupCurveSample: Sendable, Equatable {
    public let percent: Double
    public let stage: SetupProcessStage
    public let remainingSeconds: Int
    public let isDone: Bool

    public init(percent: Double, stage: SetupProcessStage, remainingSeconds: Int, isDone: Bool) {
        self.percent = percent
        self.stage = stage
        self.remainingSeconds = remainingSeconds
        self.isDone = isDone
    }

    public var formattedPercentTwoDigits: String {
        String(format: "%02d", Int(percent.rounded()))
    }

    public var metaText: String {
        isDone ? "Opening your library" : "~\(remainingSeconds)s remaining"
    }
}

public enum SetupCurve {
    /// Real cold Apple M4 setup duration (16.77s wineboot + 0.23s batched regedit + 0.08s DXMT).
    public static let defaultTotalDurationMs: Double = 17_100.0

    public static func evaluate(
        elapsedMs: Double,
        totalDurationMs: Double = defaultTotalDurationMs
    ) -> SetupCurveSample {
        let clampedElapsed = max(0.0, elapsedMs)
        let t = min(1.0, clampedElapsed / totalDurationMs)
        let pct: Double
        if t < 0.96 {
            let u = t / 0.96
            pct = 94.0 * (1.0 - pow(1.0 - u, 1.55))
        } else {
            let u = (t - 0.96) / 0.04
            pct = 94.0 + 6.0 * u
        }

        let boundedPct = min(100.0, max(0.0, pct))
        let isDone = t >= 1.0
        let remainingMs = max(0.0, totalDurationMs - clampedElapsed)
        let remSec = isDone ? 0 : max(1, Int(ceil(remainingMs / 1000.0)))
        let stage = SetupProcessStage.forProgress(boundedPct, isDone: isDone)

        return SetupCurveSample(
            percent: boundedPct,
            stage: stage,
            remainingSeconds: remSec,
            isDone: isDone
        )
    }
}

// MARK: - Quiet Background Rail Phase State Machine

public enum BackgroundRailPhase: Equatable, Sendable {
    case hidden
    case progress
    case ringDraw
    case thugalgalDissolve(fixedElapsedMs: Double?)
    case dismissed
}

// MARK: - Subprocess Hook for Real `m4run` Engine

public struct M4RunProcessResult: Sendable, Equatable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String
}

public protocol M4RunExecuting: Sendable {
    func runInit(mode: String) async throws -> M4RunProcessResult
}

/// Real native subprocess runner invoking the `m4run` Rust binary when present.
public struct NativeM4RunExecutor: M4RunExecuting {
    public let executableURL: URL

    public init(executableURL: URL) {
        self.executableURL = executableURL
    }

    public static func discoverExecutable() -> URL? {
        let fm = FileManager.default
        let candidates = [
            URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("target/release/m4run"),
            URL(fileURLWithPath: fm.currentDirectoryPath).appendingPathComponent("../../target/release/m4run"),
            URL(fileURLWithPath: "/usr/local/bin/m4run"),
            URL(fileURLWithPath: "/opt/homebrew/bin/m4run")
        ]
        return candidates.first { fm.isExecutableFile(atPath: $0.path) }
    }

    public func runInit(mode: String = "dxmt") async throws -> M4RunProcessResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = executableURL
            process.arguments = ["init", "--mode", mode]

            let outPipe = Pipe()
            let errPipe = Pipe()
            process.standardOutput = outPipe
            process.standardError = errPipe

            process.terminationHandler = { proc in
                let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                let result = M4RunProcessResult(
                    exitCode: proc.terminationStatus,
                    stdout: String(decoding: outData, as: UTF8.self),
                    stderr: String(decoding: errData, as: UTF8.self)
                )
                continuation.resume(returning: result)
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }
}

// MARK: - Main-Actor Setup Coordinator

@MainActor
@Observable
public final class SetupCoordinator {
    public var sample: SetupCurveSample
    public var railPhase: BackgroundRailPhase
    public var dissolveStartTime: Date?
    public var thugalgalParticles: [ThugalgalParticle]
    public var lastProcessError: String?

    public let totalDurationMs: Double
    private let executor: (any M4RunExecuting)?
    private var tickerTask: Task<Void, Never>?
    private var processTask: Task<Void, Never>?
    private var startTime: Date?
    private var processFinishedEarly = false

    public init(
        totalDurationMs: Double = SetupCurve.defaultTotalDurationMs,
        executor: (any M4RunExecuting)? = nil,
        initialSample: SetupCurveSample = SetupCurve.evaluate(elapsedMs: 0),
        initialRailPhase: BackgroundRailPhase = .hidden
    ) {
        self.totalDurationMs = totalDurationMs
        self.executor = executor
        self.sample = initialSample
        self.railPhase = initialRailPhase
        self.thugalgalParticles = ThugalgalSimulation.sampleParticles()
    }

    public var isComplete: Bool {
        sample.isDone
    }

    public func reset() {
        tickerTask?.cancel()
        tickerTask = nil
        processTask?.cancel()
        processTask = nil
        startTime = nil
        dissolveStartTime = nil
        processFinishedEarly = false
        lastProcessError = nil
        sample = SetupCurve.evaluate(elapsedMs: 0, totalDurationMs: totalDurationMs)
        railPhase = .hidden
    }

    public func startParallelSetup(initialElapsedMs: Double = 0, runNativeProcess: Bool = false) {
        reset()
        let origin = Date().addingTimeInterval(-initialElapsedMs / 1000.0)
        startTime = origin
        railPhase = .progress
        sample = SetupCurve.evaluate(elapsedMs: initialElapsedMs, totalDurationMs: totalDurationMs)

        if runNativeProcess, let executor {
            processTask = Task {
                do {
                    let result = try await executor.runInit(mode: "dxmt")
                    await MainActor.run {
                        if result.exitCode == 0 {
                            self.processFinishedEarly = true
                        } else {
                            self.lastProcessError = result.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    }
                } catch {
                    await MainActor.run {
                        self.lastProcessError = error.localizedDescription
                    }
                }
            }
        }

        tickerTask = Task { [weak self] in
            guard let self else { return }
            while !Task.isCancelled {
                let elapsedMs = max(0, Date().timeIntervalSince(origin) * 1000.0)
                let nextSample: SetupCurveSample
                if self.processFinishedEarly {
                    nextSample = SetupCurve.evaluate(
                        elapsedMs: self.totalDurationMs,
                        totalDurationMs: self.totalDurationMs
                    )
                } else {
                    nextSample = SetupCurve.evaluate(
                        elapsedMs: elapsedMs,
                        totalDurationMs: self.totalDurationMs
                    )
                }
                self.sample = nextSample

                if nextSample.isDone {
                    await self.runCompletionDissolveSequence()
                    break
                }

                // Loop 10: Adaptive ticker cadence (33 ms smooth ramp, halving idle MainActor wakeups)
                let tickIntervalMs = nextSample.percent >= 92.0 ? 16 : 33
                try? await Task.sleep(for: .milliseconds(tickIntervalMs))
            }
        }
    }

    private func runCompletionDissolveSequence() async {
        railPhase = .ringDraw
        try? await Task.sleep(for: .milliseconds(760))
        guard !Task.isCancelled else { return }

        thugalgalParticles = ThugalgalSimulation.sampleParticles()
        dissolveStartTime = Date()
        railPhase = .thugalgalDissolve(fixedElapsedMs: nil)

        let totalDissolveMs = Int(ceil(ThugalgalSimulation.maxDurationMs(for: thugalgalParticles)))
        try? await Task.sleep(for: .milliseconds(totalDissolveMs))
        guard !Task.isCancelled else { return }
        railPhase = .dismissed
    }
}
