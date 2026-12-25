import XCTest
import SwiftUI
@testable import SteaMetalCore

final class SteaMetalTests: XCTestCase {

    // MARK: - 1. Setup Curve & Live Process Stages

    func testSetupCurveBoundariesAndMonotonicity() {
        let start = SetupCurve.evaluate(elapsedMs: 0)
        XCTAssertEqual(start.percent, 0.0, accuracy: 0.001)
        XCTAssertEqual(start.stage, .creatingPrefix)
        XCTAssertEqual(start.remainingSeconds, 18)
        XCTAssertFalse(start.isDone)
        XCTAssertEqual(start.formattedPercentTwoDigits, "00")

        let mid = SetupCurve.evaluate(elapsedMs: 8550)
        XCTAssertGreaterThan(mid.percent, 55.0)
        XCTAssertLessThan(mid.percent, 75.0)
        XCTAssertFalse(mid.isDone)

        let tailStart = SetupCurve.evaluate(elapsedMs: 17_100 * 0.96)
        XCTAssertEqual(tailStart.percent, 94.0, accuracy: 0.01)
        XCTAssertEqual(tailStart.stage, .linkingLibrary)

        let end = SetupCurve.evaluate(elapsedMs: 17_100)
        XCTAssertEqual(end.percent, 100.0, accuracy: 0.001)
        XCTAssertEqual(end.stage, .almostThere)
        XCTAssertEqual(end.remainingSeconds, 0)
        XCTAssertEqual(end.metaText, "Opening your library")
        XCTAssertTrue(end.isDone)

        // Verify strict non-decreasing progression across the full 17.1s timeline
        var previous = -1.0
        for step in stride(from: 0.0, through: 17_100.0, by: 250.0) {
            let s = SetupCurve.evaluate(elapsedMs: step)
            XCTAssertGreaterThanOrEqual(s.percent, previous)
            previous = s.percent
        }
    }

    func testLiveProcessStageThresholds() {
        XCTAssertEqual(SetupProcessStage.forProgress(0, isDone: false), .creatingPrefix)
        XCTAssertEqual(SetupProcessStage.forProgress(33.9, isDone: false), .creatingPrefix)
        XCTAssertEqual(SetupProcessStage.forProgress(34.0, isDone: false), .initializingGraphics)
        XCTAssertEqual(SetupProcessStage.forProgress(61.9, isDone: false), .initializingGraphics)
        XCTAssertEqual(SetupProcessStage.forProgress(62.0, isDone: false), .applyingTuning)
        XCTAssertEqual(SetupProcessStage.forProgress(77.9, isDone: false), .applyingTuning)
        XCTAssertEqual(SetupProcessStage.forProgress(78.0, isDone: false), .mappingController)
        XCTAssertEqual(SetupProcessStage.forProgress(91.9, isDone: false), .mappingController)
        XCTAssertEqual(SetupProcessStage.forProgress(92.0, isDone: false), .linkingLibrary)
        XCTAssertEqual(SetupProcessStage.forProgress(99.9, isDone: false), .linkingLibrary)
        XCTAssertEqual(SetupProcessStage.forProgress(100.0, isDone: false), .almostThere)
        XCTAssertEqual(SetupProcessStage.forProgress(45.0, isDone: true), .almostThere)
    }

    // MARK: - 2. Spring Shake Damped Harmonic Math

    func testSpringShakeDampedHarmonicBehavior() {
        // Endpoints return exact 0 displacement
        XCTAssertEqual(SpringShakeMath.offset(progress: 0.0), 0.0, accuracy: 1e-9)
        XCTAssertEqual(SpringShakeMath.offset(progress: 1.0), 0.0, accuracy: 1e-9)
        XCTAssertEqual(SpringShakeMath.offset(progress: -0.2), 0.0, accuracy: 1e-9)
        XCTAssertEqual(SpringShakeMath.offset(progress: 1.5), 0.0, accuracy: 1e-9)

        // First positive crest near u = 1 / (2 * 5.2) ~= 0.096
        let firstCrest = SpringShakeMath.offset(progress: 0.096)
        XCTAssertGreaterThan(firstCrest, 5.0)
        XCTAssertLessThanOrEqual(firstCrest, SpringShakeMath.defaultAmplitude)

        // Second negative trough near u = 3 / (2 * 5.2) ~= 0.288
        let firstTrough = SpringShakeMath.offset(progress: 0.288)
        XCTAssertLessThan(firstTrough, -1.5)
        XCTAssertLessThan(abs(firstTrough), abs(firstCrest))

        // Exponential damping shrinks tail amplitude cleanly below 0.15pt
        let lateTail = abs(SpringShakeMath.offset(progress: 0.85))
        XCTAssertLessThan(lateTail, 0.15)
    }

    // MARK: - 3. Thugalgal 80-Particle Sampling & Physics

    func testThugalgalParticleSamplingAndDrift() {
        let particlesA = ThugalgalSimulation.sampleParticles(seed: 42)
        let particlesB = ThugalgalSimulation.sampleParticles(seed: 42)
        XCTAssertEqual(particlesA, particlesB, "Deterministic seed must reproduce identical particles")
        XCTAssertEqual(particlesA.count, 80)

        let ringParticles = particlesA.filter { $0.source == .ring }
        let tickParticles = particlesA.filter { $0.source == .checkmark }
        XCTAssertEqual(ringParticles.count, 48)
        XCTAssertEqual(tickParticles.count, 32)

        // Ring particles are sampled within tolerance of r = 10.2 around (72, 59)
        for p in ringParticles {
            let dist = hypot(p.x0 - ThugalgalSimulation.ringCenterX, p.y0 - ThugalgalSimulation.ringCenterY)
            XCTAssertGreaterThanOrEqual(dist, 9.5)
            XCTAssertLessThanOrEqual(dist, 10.9)
            XCTAssertGreaterThan(p.vx0, 0, "Breeze drifts right")
            XCTAssertLessThan(p.vy0, 0, "Breeze lifts upward")
        }

        // At t = 0 all 80 particles are alive and anchored
        let aliveAtZero = particlesA.compactMap { ThugalgalSimulation.evaluate($0, at: 0) }
        XCTAssertEqual(aliveAtZero.count, 80)

        // At t = 250ms, some grains have detached and shifted up-right
        let displacedCount = particlesA.filter { p in
            guard let state = ThugalgalSimulation.evaluate(p, at: 250) else { return false }
            return state.x > p.x0 + 1.0 && state.y < p.y0 - 0.5
        }.count
        XCTAssertGreaterThan(displacedCount, 20)

        // Past max lifetime all particles have dissolved completely
        let maxLife = ThugalgalSimulation.maxDurationMs(for: particlesA) + 10.0
        let aliveAtEnd = particlesA.compactMap { ThugalgalSimulation.evaluate($0, at: maxLife) }
        XCTAssertEqual(aliveAtEnd.count, 0)
    }

    // MARK: - 4. Liquid Ceramic QR Matrix & Official Valve Steam SVG Geometry

    func testLiquidCeramicQRMatrixValidation() {
        XCTAssertEqual(LiquidCeramicQRMatrix.canonicalRows.count, 25)
        XCTAssertEqual(LiquidCeramicQRMatrix.canonicalGrid.count, 25)
        for row in LiquidCeramicQRMatrix.canonicalGrid {
            XCTAssertEqual(row.count, 25)
        }

        // Finder eye corners and 7x7 center emblem reserve must never report active data cells
        for r in 0..<8 {
            for c in 0..<8 {
                XCTAssertFalse(LiquidCeramicQRMatrix.isDataCell(row: r, col: c))
                XCTAssertFalse(LiquidCeramicQRMatrix.isDataCell(row: r, col: 24 - c))
                XCTAssertFalse(LiquidCeramicQRMatrix.isDataCell(row: 24 - r, col: c))
            }
        }
        for r in 9...15 {
            for c in 9...15 {
                XCTAssertFalse(LiquidCeramicQRMatrix.isDataCell(row: r, col: c))
            }
        }

        // Verify valid active data modules exist across data region
        var activeCount = 0
        for r in 0..<25 {
            for c in 0..<25 {
                if LiquidCeramicQRMatrix.isDataCell(row: r, col: c) {
                    activeCount += 1
                }
            }
        }
        XCTAssertGreaterThan(activeCount, 120)
    }

    func testOfficialSteamSVGPathBounds() {
        let discBounds = OfficialSteamLogoGeometry.discPath.boundingRect
        XCTAssertGreaterThan(discBounds.width, 60.0)
        XCTAssertLessThanOrEqual(discBounds.width, 65.0)
        XCTAssertGreaterThan(discBounds.height, 60.0)
        XCTAssertLessThanOrEqual(discBounds.height, 65.0)

        let armBounds = OfficialSteamLogoGeometry.armPath.boundingRect
        XCTAssertGreaterThan(armBounds.width, 48.0)
        XCTAssertLessThanOrEqual(armBounds.width, 60.0)
        XCTAssertGreaterThan(armBounds.height, 36.0)
        XCTAssertLessThanOrEqual(armBounds.height, 50.0)
    }

    // MARK: - 5. Auth State Transitions & Flow Coordination

    @MainActor
    func testAuthStateTransitionsInvalidAndValidCredentials() async {
        let setup = SetupCoordinator(totalDurationMs: 17_100)
        let model = AppFlowModel(setup: setup, authService: PreviewSteamAuthService())

        XCTAssertEqual(model.beat, .welcome)
        model.beginParallelSignIn(runNativeProcess: false)
        XCTAssertEqual(model.beat, .signIn)
        XCTAssertEqual(setup.railPhase, .progress)

        // Empty or wrong password must trigger invalid credentials + spring shake
        model.accountName = "player.m4"
        model.password = "wrong"
        model.submitCredentials()
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertEqual(model.authState, .invalidCredentials(message: "Incorrect account name or password."))
        XCTAssertEqual(model.beat, .signIn)

        // Editing clears the error cleanly
        model.clearCredentialsError()
        XCTAssertEqual(model.authState, .idle)

        // Valid credentials while setup is still running transitions to EarlyProgress
        model.password = "validpass"
        model.submitCredentials()
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertTrue(model.authState.isAuthenticated)
        XCTAssertEqual(model.beat, .earlyProgress)

        setup.reset()
    }

    @MainActor
    func testQRSignInAfterSetupCompleteGoesToConnected() {
        let finishedSample = SetupCurve.evaluate(elapsedMs: SetupCurve.defaultTotalDurationMs)
        let setup = SetupCoordinator(
            initialSample: finishedSample,
            initialRailPhase: .dismissed
        )
        let model = AppFlowModel(setup: setup, authService: PreviewSteamAuthService(), initialBeat: .signIn)
        model.approveQRScan()

        XCTAssertTrue(model.authState.isAuthenticated)
        XCTAssertEqual(model.beat, .connected)
    }
}
