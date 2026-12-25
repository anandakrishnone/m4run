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

    // MARK: - 6. Locked Center Stage + Soft Focus + Deep Cast Carousel Math

    func testCarouselCircularDistanceAndWrapping() {
        let count = 12
        XCTAssertEqual(CarouselLayoutEngine.circularDistance(index: 0, activeIndex: 0, count: count), 0)
        XCTAssertEqual(CarouselLayoutEngine.circularDistance(index: 1, activeIndex: 0, count: count), 1)
        XCTAssertEqual(CarouselLayoutEngine.circularDistance(index: 2, activeIndex: 0, count: count), 2)
        // Left flanks wrap cleanly from end of catalog
        XCTAssertEqual(CarouselLayoutEngine.circularDistance(index: 11, activeIndex: 0, count: count), -1)
        XCTAssertEqual(CarouselLayoutEngine.circularDistance(index: 10, activeIndex: 0, count: count), -2)

        // Stepping wraps cleanly in both directions
        XCTAssertEqual(CarouselLayoutEngine.stepIndex(current: 0, delta: -1, count: count), 11)
        XCTAssertEqual(CarouselLayoutEngine.stepIndex(current: 11, delta: 1, count: count), 0)
        XCTAssertEqual(CarouselLayoutEngine.stepIndex(current: 5, delta: -2, count: count), 3)
    }

    func testCarouselSoftFocusLayoutGeometryAndVeils() {
        let vw: CGFloat = 1220.0
        XCTAssertEqual(CarouselLayoutEngine.viewportScale(for: vw), 1.0, accuracy: 1e-6)
        XCTAssertEqual(CarouselLayoutEngine.viewportScale(for: 600.0), 0.62, accuracy: 1e-6)
        XCTAssertEqual(CarouselLayoutEngine.viewportScale(for: 1600.0), 1.0, accuracy: 1e-6)

        let cardSize = CarouselLayoutEngine.cardSize(for: vw)
        XCTAssertEqual(cardSize.width, 532.0, accuracy: 1e-6)
        XCTAssertEqual(cardSize.height, 298.0, accuracy: 1e-6)

        // Active front hero card
        let active = CarouselLayoutEngine.layout(index: 0, activeIndex: 0, count: 12, viewportWidth: vw, isDark: true)
        XCTAssertTrue(active.isActive)
        XCTAssertEqual(active.offsetX, 0.0, accuracy: 1e-6)
        XCTAssertEqual(active.offsetY, -4.0, accuracy: 1e-6)
        XCTAssertEqual(active.scale, 1.0, accuracy: 1e-6)
        XCTAssertEqual(active.zIndex, 30.0)
        XCTAssertEqual(active.blurRadius, 0.0, accuracy: 1e-6)
        XCTAssertEqual(active.brightnessMultiplier, 1.0, accuracy: 1e-6)
        XCTAssertEqual(active.saturation, 1.0, accuracy: 1e-6)
        XCTAssertEqual(active.veilOpacity, 0.0, accuracy: 1e-6)

        // Right flank 1 (Dark vs Light veil)
        let flank1Dark = CarouselLayoutEngine.layout(index: 1, activeIndex: 0, count: 12, viewportWidth: vw, isDark: true)
        let flank1Light = CarouselLayoutEngine.layout(index: 1, activeIndex: 0, count: 12, viewportWidth: vw, isDark: false)
        XCTAssertFalse(flank1Dark.isLeftFlank)
        XCTAssertEqual(flank1Dark.offsetX, 330.0, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.offsetY, 4.0, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.scale, 0.84, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.opacity, 1.0, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.zIndex, 20.0)
        XCTAssertEqual(flank1Dark.blurRadius, 1.8, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.brightnessMultiplier, 0.74, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.saturation, 0.84, accuracy: 1e-6)
        XCTAssertEqual(flank1Dark.veilOpacity, 0.86, accuracy: 1e-6)
        XCTAssertEqual(flank1Light.veilOpacity, 0.62, accuracy: 1e-6)

        // Left flank 2
        let flank2Left = CarouselLayoutEngine.layout(index: 10, activeIndex: 0, count: 12, viewportWidth: vw, isDark: true)
        XCTAssertTrue(flank2Left.isLeftFlank)
        XCTAssertEqual(flank2Left.offsetX, -552.0, accuracy: 1e-6)
        XCTAssertEqual(flank2Left.scale, 0.68, accuracy: 1e-6)
        XCTAssertEqual(flank2Left.zIndex, 10.0)
        XCTAssertEqual(flank2Left.blurRadius, 4.2, accuracy: 1e-6)
        XCTAssertEqual(flank2Left.brightnessMultiplier, 0.48, accuracy: 1e-6)
        XCTAssertEqual(flank2Left.veilOpacity, 0.96, accuracy: 1e-6)

        // Far back card suppresses wrap-around transition
        let backWrap = CarouselLayoutEngine.layout(index: 6, activeIndex: 0, count: 12, viewportWidth: vw, isDark: true)
        XCTAssertTrue(backWrap.suppressTransition)
        XCTAssertFalse(backWrap.isInteractive)
        XCTAssertEqual(backWrap.opacity, 0.0, accuracy: 1e-6)
    }

    func testLockedDeepCastElevationShadowSpecs() {
        XCTAssertEqual(DeepCastElevation.cornerRadius, 28.0)
        XCTAssertEqual(DeepCastElevation.activeBorderWidth, 1.5)

        let dark = DeepCastElevation.layers(isDark: true)
        let light = DeepCastElevation.layers(isDark: false)
        XCTAssertEqual(dark.count, 4)
        XCTAssertEqual(light.count, 4)

        // Verify symmetric lateral cast shadows overhanging recessed flanks
        XCTAssertEqual(dark[2].offsetX, -28.0)
        XCTAssertEqual(dark[3].offsetX, 28.0)
        XCTAssertEqual(dark[1].offsetY, 38.0)
        XCTAssertEqual(dark[1].shadowRadius, 37.0, accuracy: 1e-6)
        XCTAssertEqual(dark[1].insetAmount, 8.0, accuracy: 1e-6)

        XCTAssertEqual(light[2].offsetX, -24.0)
        XCTAssertEqual(light[3].offsetX, 24.0)
        XCTAssertEqual(light[1].offsetY, 38.0)
        XCTAssertEqual(light[1].shadowRadius, 34.0, accuracy: 1e-6)
        XCTAssertEqual(light[1].insetAmount, 10.0, accuracy: 1e-6)
    }

    func testDefaultGameLibraryCatalogMetadata() {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        XCTAssertEqual(games.count, 12)
        XCTAssertEqual(games[0].title, "It Takes Two")
        XCTAssertEqual(games[0].primaryActionLabel, "Play")
        XCTAssertEqual(games[0].carouselMetaLine, "60 FPS · DXMT + MSync · 1080p · Played today")
        XCTAssertEqual(games[8].title, "Cyberpunk 2077")
        XCTAssertEqual(games[8].primaryActionLabel, "Install")
    }

    // MARK: - 7. Locked Element 02: Minimal Symmetric Hero Bar & Info Whisper Pill

    func testHeroInfoSummaryFormattingForInstalledAndCloudGames() {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)

        // Installed games show fps, engine, resolution, size, and played short label
        XCTAssertEqual(
            games[0].infoSummary,
            "60 FPS · DXMT + MSync · 1080p · 48.4 GB · Played today"
        )
        XCTAssertEqual(
            games[2].infoSummary,
            "120 FPS · Native Metal · 1440p · 9.2 GB · 5 days ago"
        )

        // Cloud games show Steam Cloud, size, engine, and fps
        XCTAssertEqual(
            games[8].infoSummary,
            "Steam Cloud · 70.1 GB · D3DMetal 4 · 60 FPS"
        )
        XCTAssertEqual(
            games[9].infoSummary,
            "Steam Cloud · 15.4 GB · DXMT + MSync · 120 FPS"
        )
    }

    @MainActor
    func testHeroInfoWhisperToggleState() {
        let model = AppFlowModel(
            games: GameLibraryCatalog.defaultGames(resolveLocalArt: false),
            initialBeat: .home
        )

        // Hidden by default (zero static spec clutter)
        XCTAssertFalse(model.isHeroInfoExpanded)

        model.toggleHeroInfo()
        XCTAssertTrue(model.isHeroInfoExpanded)

        model.toggleHeroInfo()
        XCTAssertFalse(model.isHeroInfoExpanded)

        model.setHeroInfoExpanded(true)
        XCTAssertTrue(model.isHeroInfoExpanded)
    }

    // MARK: - 8. Locked Element 03: Open Editorial Header, All Games Filter/Search & Transitions

    func testAllGamesLibraryFilteringAndSearch() {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)

        let all = GameLibrarySearchEngine.filter(games: games, filter: .all, query: "")
        let installed = GameLibrarySearchEngine.filter(games: games, filter: .installed, query: "")
        let cloud = GameLibrarySearchEngine.filter(games: games, filter: .cloud, query: "")

        XCTAssertEqual(all.count, 12)
        XCTAssertEqual(installed.count, 8)
        XCTAssertEqual(cloud.count, 4)
        XCTAssertTrue(installed.allSatisfy { $0.game.installed })
        XCTAssertTrue(cloud.allSatisfy { !$0.game.installed })
        XCTAssertEqual(GameLibrarySearchEngine.countLabel(for: 1), "1 game")
        XCTAssertEqual(GameLibrarySearchEngine.countLabel(for: 12), "12 games")

        // Case-insensitive search across title, engine, tag, fps, and resolution
        let byTitle = GameLibrarySearchEngine.filter(games: games, filter: .all, query: "  hollow  ")
        XCTAssertEqual(byTitle.map(\.game.title), ["Hollow Knight"])
        XCTAssertEqual(byTitle.first?.index, 2)

        let byEngine = GameLibrarySearchEngine.filter(games: games, filter: .all, query: "D3DMetal 4")
        XCTAssertEqual(byEngine.count, 3)

        let byEngineCloud = GameLibrarySearchEngine.filter(games: games, filter: .cloud, query: "d3dmetal")
        XCTAssertEqual(byEngineCloud.map(\.game.title), ["Cyberpunk 2077", "Control"])

        let noMatch = GameLibrarySearchEngine.filter(games: games, filter: .all, query: "nonexistent-title")
        XCTAssertTrue(noMatch.isEmpty)

        // Verify responsive grid column counts
        XCTAssertEqual(AllGamesLibraryView.columnCount(for: 1092), 4)
        XCTAssertEqual(AllGamesLibraryView.columnCount(for: 760), 3)
        XCTAssertEqual(AllGamesLibraryView.columnCount(for: 480), 2)
    }

    @MainActor
    func testAllGamesAndCarouselStateTransitions() {
        let model = AppFlowModel(
            games: GameLibraryCatalog.defaultGames(resolveLocalArt: false),
            initialBeat: .home
        )

        XCTAssertFalse(model.isAllGamesOpen)
        XCTAssertEqual(model.activeGameIndex, 0)

        model.openAllGames()
        XCTAssertTrue(model.isAllGamesOpen)

        // Picking a game from All Games selects it and returns cleanly to Carousel
        model.pickGameFromAllGames(at: 5)
        XCTAssertEqual(model.activeGameIndex, 5)
        XCTAssertFalse(model.isAllGamesOpen)

        // Re-opening and using Left Back returns to Carousel keeping active selection
        model.openAllGames()
        XCTAssertTrue(model.isAllGamesOpen)
        model.closeAllGames()
        XCTAssertFalse(model.isAllGamesOpen)
        XCTAssertEqual(model.activeGameIndex, 5)
    }

    // MARK: - 9. Locked Element 03c: Bootstrap Sculpt Controller Icon Circle

    func testBootstrapControllerSVGPathBounds() {
        let shellBounds = BootstrapControllerIconGeometry.shellPath.boundingRect
        let controlsBounds = BootstrapControllerIconGeometry.controlsPath.boundingRect
        let combined = BootstrapControllerIconGeometry.combinedBoundingRect

        XCTAssertFalse(shellBounds.isEmpty)
        XCTAssertFalse(controlsBounds.isEmpty)

        // Full bi:controller shell fits cleanly inside the 0...16 unit square
        XCTAssertGreaterThanOrEqual(combined.minX, -0.05)
        XCTAssertGreaterThanOrEqual(combined.minY, 0.0)
        XCTAssertLessThanOrEqual(combined.maxX, 16.05)
        XCTAssertLessThanOrEqual(combined.maxY, 16.0)
        XCTAssertGreaterThan(shellBounds.width, 14.5)
        XCTAssertGreaterThan(shellBounds.height, 9.5)

        // Face buttons and D-pad sit strictly inside the shell interior
        XCTAssertGreaterThan(controlsBounds.minX, shellBounds.minX)
        XCTAssertLessThan(controlsBounds.maxX, shellBounds.maxX)
        XCTAssertGreaterThan(controlsBounds.minY, shellBounds.minY)
        XCTAssertLessThan(controlsBounds.maxY, shellBounds.maxY)

        // Exact locked 0.82x optical scale inside 36x36 header circle
        XCTAssertEqual(BootstrapControllerIconGeometry.lockedHeaderIconSize, 21.25, accuracy: 0.01)
    }

    @MainActor
    func testControllersPanelToggleAndCloseState() {
        let model = AppFlowModel(
            games: GameLibraryCatalog.defaultGames(resolveLocalArt: false),
            initialBeat: .home
        )

        XCTAssertFalse(model.isControllersPanelOpen)

        model.toggleControllersPanel()
        XCTAssertTrue(model.isControllersPanelOpen)

        model.toggleControllersPanel()
        XCTAssertFalse(model.isControllersPanelOpen)

        model.toggleControllersPanel()
        XCTAssertTrue(model.isControllersPanelOpen)
        model.closeControllersPanel()
        XCTAssertFalse(model.isControllersPanelOpen)
    }

    // MARK: - 10. Adaptive Library Count Physics (0 / 1 / 2 / 3 / 4 / 5 / 12 Games)

    func testAdaptiveCountCircularThresholdAndSignedOffsets() {
        for count in [0, 1, 2, 3, 4] {
            XCTAssertFalse(CarouselLayoutEngine.isCircular(count: count))
        }
        for count in [5, 12] {
            XCTAssertTrue(CarouselLayoutEngine.isCircular(count: count))
        }

        // 1 game: single centered Deep Cast hero card
        let single = CarouselLayoutEngine.layout(index: 0, activeIndex: 0, count: 1, viewportWidth: 1220, isDark: true)
        XCTAssertEqual(single.signedDistance, 0)
        XCTAssertEqual(single.offsetX, 0.0, accuracy: 1e-6)
        XCTAssertEqual(single.offsetY, -4.0, accuracy: 1e-6)
        XCTAssertEqual(single.scale, 1.0, accuracy: 1e-6)
        XCTAssertEqual(single.opacity, 1.0, accuracy: 1e-6)
        XCTAssertTrue(single.isActive)

        // 2 games: strictly linear signed offsets (zero fake circular wrap)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 0, count: 2), 0)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 1, activeIndex: 0, count: 2), 1)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 1, count: 2), -1)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 1, activeIndex: 1, count: 2), 0)

        // 3 games: bounded linear deck
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 2, activeIndex: 0, count: 3), 2)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 2, count: 3), -2)

        // 4 games: still bounded linear (index 3 stays +3 right of 0, never wraps to -1)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 3, activeIndex: 0, count: 4), 3)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 3, count: 4), -3)
        let card3Of4 = CarouselLayoutEngine.layout(index: 3, activeIndex: 0, count: 4, viewportWidth: 1220, isDark: true)
        XCTAssertFalse(card3Of4.suppressTransition)

        // 5 games: crosses circular threshold (index 4 wraps to -1 left of 0)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 4, activeIndex: 0, count: 5), -1)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 4, count: 5), 1)

        // 12 games: infinite circular wrap
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 11, activeIndex: 0, count: 12), -1)
        XCTAssertEqual(CarouselLayoutEngine.signedDistance(index: 0, activeIndex: 11, count: 12), 1)
    }

    func testAdaptiveStepClampingBounceAndWrapping() {
        // 0 and 1 games: stay clamped with zero bounce
        XCTAssertEqual(CarouselLayoutEngine.resolveStep(current: 0, delta: 1, count: 0), CarouselStepOutcome(nextIndex: 0, hitBoundary: false, bounceOffsetX: 0))
        XCTAssertEqual(CarouselLayoutEngine.resolveStep(current: 0, delta: 1, count: 1), CarouselStepOutcome(nextIndex: 0, hitBoundary: false, bounceOffsetX: 0))
        XCTAssertEqual(CarouselLayoutEngine.resolveStep(current: 0, delta: -1, count: 1), CarouselStepOutcome(nextIndex: 0, hitBoundary: false, bounceOffsetX: 0))

        // 2 games: bounded linear clamping + 14pt rubber-band nudge
        let leftHit2 = CarouselLayoutEngine.resolveStep(current: 0, delta: -1, count: 2)
        XCTAssertEqual(leftHit2, CarouselStepOutcome(nextIndex: 0, hitBoundary: true, bounceOffsetX: 14.0))

        let moveRight2 = CarouselLayoutEngine.resolveStep(current: 0, delta: 1, count: 2)
        XCTAssertEqual(moveRight2, CarouselStepOutcome(nextIndex: 1, hitBoundary: false, bounceOffsetX: 0))

        let rightHit2 = CarouselLayoutEngine.resolveStep(current: 1, delta: 1, count: 2)
        XCTAssertEqual(rightHit2, CarouselStepOutcome(nextIndex: 1, hitBoundary: true, bounceOffsetX: -14.0))

        // 3 & 4 games: bounded at edges, free in middle
        XCTAssertTrue(CarouselLayoutEngine.resolveStep(current: 2, delta: 1, count: 3).hitBoundary)
        XCTAssertFalse(CarouselLayoutEngine.resolveStep(current: 1, delta: 1, count: 3).hitBoundary)
        XCTAssertTrue(CarouselLayoutEngine.resolveStep(current: 0, delta: -1, count: 4).hitBoundary)
        XCTAssertTrue(CarouselLayoutEngine.resolveStep(current: 3, delta: 1, count: 4).hitBoundary)

        // 5 & 12 games: infinite circular wrap, never hits boundary
        let wrapLeft5 = CarouselLayoutEngine.resolveStep(current: 0, delta: -1, count: 5)
        XCTAssertEqual(wrapLeft5, CarouselStepOutcome(nextIndex: 4, hitBoundary: false, bounceOffsetX: 0))

        let wrapRight5 = CarouselLayoutEngine.resolveStep(current: 4, delta: 1, count: 5)
        XCTAssertEqual(wrapRight5, CarouselStepOutcome(nextIndex: 0, hitBoundary: false, bounceOffsetX: 0))

        let wrapLeft12 = CarouselLayoutEngine.resolveStep(current: 0, delta: -1, count: 12)
        XCTAssertEqual(wrapLeft12, CarouselStepOutcome(nextIndex: 11, hitBoundary: false, bounceOffsetX: 0))
    }

    func testAdaptiveStepButtonsProgressBarAndAllGamesHeaderVisibility() {
        // 0 and 1 games: hide < / > step buttons and hide bottom progress segments
        for count in [0, 1] {
            let state = CarouselLayoutEngine.stepButtonState(activeIndex: 0, count: count)
            XCTAssertFalse(state.showStepButtons)
            XCTAssertFalse(state.showProgressSegments)
            XCTAssertFalse(state.canStepPrevious)
            XCTAssertFalse(state.canStepNext)
        }

        // 2 games: index 0 dims < only; index 1 dims > only
        let s2Left = CarouselLayoutEngine.stepButtonState(activeIndex: 0, count: 2)
        XCTAssertTrue(s2Left.showStepButtons)
        XCTAssertTrue(s2Left.showProgressSegments)
        XCTAssertTrue(s2Left.isPreviousDimmed)
        XCTAssertFalse(s2Left.isNextDimmed)

        let s2Right = CarouselLayoutEngine.stepButtonState(activeIndex: 1, count: 2)
        XCTAssertTrue(s2Right.showStepButtons)
        XCTAssertFalse(s2Right.isPreviousDimmed)
        XCTAssertTrue(s2Right.isNextDimmed)

        // 3 games: middle index has both arrows active
        let s3Mid = CarouselLayoutEngine.stepButtonState(activeIndex: 1, count: 3)
        XCTAssertTrue(s3Mid.showStepButtons)
        XCTAssertFalse(s3Mid.isPreviousDimmed)
        XCTAssertFalse(s3Mid.isNextDimmed)

        // 5 and 12 games: arrows never dim even at 0 or count - 1
        for count in [5, 12] {
            let atStart = CarouselLayoutEngine.stepButtonState(activeIndex: 0, count: count)
            let atEnd = CarouselLayoutEngine.stepButtonState(activeIndex: count - 1, count: count)
            XCTAssertTrue(atStart.canStepPrevious && atStart.canStepNext)
            XCTAssertTrue(atEnd.canStepPrevious && atEnd.canStepNext)
            XCTAssertTrue(atStart.showProgressSegments)
        }

        // Header All Games button hidden when open OR when 0 games
        XCTAssertFalse(CarouselLayoutEngine.shouldShowAllGamesButton(isAllGamesOpen: false, gameCount: 0))
        XCTAssertFalse(CarouselLayoutEngine.shouldShowAllGamesButton(isAllGamesOpen: true, gameCount: 12))
        XCTAssertTrue(CarouselLayoutEngine.shouldShowAllGamesButton(isAllGamesOpen: false, gameCount: 1))
        XCTAssertTrue(CarouselLayoutEngine.shouldShowAllGamesButton(isAllGamesOpen: false, gameCount: 12))
    }

    func testAllGamesDynamicPlaceholderAndContextAwareEmptyMessages() {
        XCTAssertEqual(GameLibrarySearchEngine.searchPlaceholder(for: 0), "Search 0 Steam games...")
        XCTAssertEqual(GameLibrarySearchEngine.searchPlaceholder(for: 1), "Search 1 Steam game...")
        XCTAssertEqual(GameLibrarySearchEngine.searchPlaceholder(for: 2), "Search 2 Steam games...")
        XCTAssertEqual(GameLibrarySearchEngine.searchPlaceholder(for: 12), "Search 12 Steam games...")

        let queryEmpty = GameLibrarySearchEngine.emptyStateCopy(filter: .all, query: "  Portal  ")
        XCTAssertEqual(queryEmpty.message, "No games match \"Portal\".")
        XCTAssertEqual(queryEmpty.resetButtonTitle, "Clear search")

        let cloudEmpty = GameLibrarySearchEngine.emptyStateCopy(filter: .cloud, query: "")
        XCTAssertEqual(cloudEmpty.message, "No cloud-only games in your library.")
        XCTAssertEqual(cloudEmpty.resetButtonTitle, "Show all")

        let installedEmpty = GameLibrarySearchEngine.emptyStateCopy(filter: .installed, query: "")
        XCTAssertEqual(installedEmpty.message, "No installed games yet.")
        XCTAssertEqual(installedEmpty.resetButtonTitle, "Show all")

        let allEmpty = GameLibrarySearchEngine.emptyStateCopy(filter: .all, query: "")
        XCTAssertEqual(allEmpty.message, "Your library is empty.")
        XCTAssertNil(allEmpty.resetButtonTitle)
    }

    @MainActor
    func testEmptyLibraryGuardsAllGamesAndHeroInfo() {
        let model = AppFlowModel(games: [], initialBeat: .home)
        model.openAllGames()
        XCTAssertFalse(model.isAllGamesOpen)
        model.toggleHeroInfo()
        XCTAssertFalse(model.isHeroInfoExpanded)
    }

    // MARK: - 11. Locked 0-Games Empty Library State (Crosshair + Satin Ribbon + Orbit Ring)

    func testEmptyLibrarySpecGeometryAndSatinRibbonTokens() {
        XCTAssertEqual(EmptyLibrarySpec.orbitDiameter, 148.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.orbitBorderWidth, 1.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.orbitHoverScale, 1.05, accuracy: 1e-6)

        XCTAssertEqual(EmptyLibrarySpec.bubbleDiameter, 112.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.bubbleBorderWidth, 1.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.bubbleHoverScale, 1.035, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.bubblePressScale, 0.95, accuracy: 1e-6)

        XCTAssertEqual(EmptyLibrarySpec.plusFrameSize, 42.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.plusBarThickness, 2.3625, accuracy: 1e-4)
        XCTAssertEqual(EmptyLibrarySpec.plusBarLength, 31.5, accuracy: 1e-4)
        XCTAssertEqual(EmptyLibrarySpec.plusHoverScale, 1.06, accuracy: 1e-6)

        XCTAssertEqual(EmptyLibrarySpec.headingSpacingBelowVessel, 32.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.headingFontSize, 28.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.headingTracking, -0.9, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.syncSpacingBelowHeading, 24.0, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.syncFontSize, 12.5, accuracy: 1e-6)
        XCTAssertEqual(EmptyLibrarySpec.syncBaseOpacity, 0.70, accuracy: 1e-6)

        // Satin Ribbon Dark & Light 4-stop diagonal highlight bands
        XCTAssertEqual(EmptyLibrarySpec.darkRibbonStops.count, 4)
        XCTAssertEqual(EmptyLibrarySpec.darkRibbonStops[0].hex, 0xCFD7E4)
        XCTAssertEqual(EmptyLibrarySpec.darkRibbonStops[1].hex, 0xFFFFFF)
        XCTAssertEqual(EmptyLibrarySpec.darkRibbonStops[2].hex, 0xF5F7FB)
        XCTAssertEqual(EmptyLibrarySpec.darkRibbonStops[3].hex, 0xA8B4C7)

        XCTAssertEqual(EmptyLibrarySpec.lightRibbonStops.count, 4)
        XCTAssertEqual(EmptyLibrarySpec.lightRibbonStops[0].hex, 0xE0E5F0)
        XCTAssertEqual(EmptyLibrarySpec.lightRibbonStops[1].hex, 0xFFFFFF)
        XCTAssertEqual(EmptyLibrarySpec.lightRibbonStops[2].hex, 0xF8F9FC)
        XCTAssertEqual(EmptyLibrarySpec.lightRibbonStops[3].hex, 0xC9D2E2)

        XCTAssertEqual(EmptyLibrarySpec.syncLabel(isSyncing: false), "Sync library")
        XCTAssertEqual(EmptyLibrarySpec.syncLabel(isSyncing: true), "Syncing...")
    }

    @MainActor
    func testEmptyLibrarySyncStateLifecycle() async {
        let model = AppFlowModel(games: [], initialBeat: .home)
        XCTAssertFalse(model.isLibrarySyncing)

        model.triggerLibrarySync(durationMs: 40)
        XCTAssertTrue(model.isLibrarySyncing)

        try? await Task.sleep(for: .milliseconds(80))
        XCTAssertFalse(model.isLibrarySyncing)

        model.triggerLibrarySync(durationMs: 500)
        XCTAssertTrue(model.isLibrarySyncing)
        model.cancelLibrarySync()
        XCTAssertFalse(model.isLibrarySyncing)
    }

    // MARK: - 12. Locked Bottom-Right Popup System (Steam Navy #162A45 + 360-Degree Ring Timer)

    func testSteamNavyPopupSpecConstantsAndRingProgress() {
        XCTAssertEqual(SteamNavyPopupSpec.surfaceHex, 0x162A45)
        XCTAssertEqual(SteamNavyPopupSpec.warningAccentHex, 0xF26D78)
        XCTAssertEqual(SteamNavyPopupSpec.cardWidth, 334.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.cardCornerRadius, 22.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.edgeInset, 24.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.stackSpacing, 10.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.maxLivePopups, 3)
        XCTAssertEqual(SteamNavyPopupSpec.defaultDuration, 4.2, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.ringVesselSize, 38.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.ringDiameter, 33.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.ringStrokeWidth, 1.75, accuracy: 1e-6)

        let base = Date(timeIntervalSince1970: 1_000)
        let liveItem = PopupToastItem(
            kind: .sync,
            title: "Library synced",
            subtitle: "12 Steam games up to date",
            duration: 4.0,
            resumedAt: base
        )
        XCTAssertEqual(liveItem.currentRemainingFraction(at: base), 1.0, accuracy: 1e-6)
        XCTAssertEqual(liveItem.currentRemainingFraction(at: base.addingTimeInterval(1.0)), 0.75, accuracy: 1e-6)
        XCTAssertEqual(liveItem.currentRemainingFraction(at: base.addingTimeInterval(5.0)), 0.0, accuracy: 1e-6)

        let explicitProgress = PopupToastItem(
            kind: .controller,
            title: "Xbox Wireless connected",
            subtitle: "Player 1 · 84% · XInput",
            progress: 0.62
        )
        XCTAssertEqual(explicitProgress.currentRemainingFraction(at: base.addingTimeInterval(100)), 0.62, accuracy: 1e-6)
    }

    @MainActor
    func testPopupToastCenterEnqueueMaxThreeEvictionPauseAndAction() {
        let center = PopupToastCenter(autoScheduleTimers: false)
        let t0 = Date(timeIntervalSince1970: 5_000)

        var actionFired = false
        let first = center.enqueue(
            kind: .controller,
            title: "Xbox Wireless connected",
            subtitle: "Player 1 · 84% · XInput",
            actionLabel: "Setup",
            duration: 4.2,
            now: t0
        ) {
            actionFired = true
        }
        let second = center.enqueue(
            kind: .sync,
            title: "Library synced",
            subtitle: "12 Steam games up to date",
            duration: 4.2,
            now: t0
        )
        let third = center.enqueue(
            kind: .launch,
            title: "Launching It Takes Two",
            subtitle: "DXMT + MSync · 60 FPS · 1080p",
            actionLabel: "Stop",
            duration: 4.2,
            now: t0
        )
        XCTAssertEqual(center.items.map(\.id), [first.id, second.id, third.id])

        // 4th enqueue evicts oldest cleanly so stack stays capped at 3
        let fourth = center.enqueue(
            kind: .warning,
            title: "Controller battery low",
            subtitle: "Xbox Wireless · 10%",
            isWarning: true,
            duration: 4.2,
            now: t0
        )
        XCTAssertEqual(center.items.count, 3)
        XCTAssertEqual(center.items.map(\.id), [second.id, third.id, fourth.id])
        XCTAssertTrue(center.items.last?.isWarning == true)

        // Hover-to-pause freezes remaining duration and resumes cleanly
        center.setPaused(true, for: second.id, now: t0.addingTimeInterval(1.2))
        let pausedItem = center.items.first { $0.id == second.id }
        XCTAssertEqual(pausedItem?.isPaused, true)
        XCTAssertEqual(pausedItem?.remainingDuration ?? 0, 3.0, accuracy: 1e-6)

        let resumeAt = t0.addingTimeInterval(3.0)
        center.setPaused(false, for: second.id, now: resumeAt)
        let resumedItem = center.items.first { $0.id == second.id }
        XCTAssertEqual(resumedItem?.isPaused, false)
        XCTAssertEqual(resumedItem?.resumedAt, resumeAt)

        // Dismiss removes target item
        center.dismiss(id: third.id)
        XCTAssertEqual(center.items.map(\.id), [second.id, fourth.id])

        // Action callback fires and dismisses toast
        let setupToast = center.enqueue(
            kind: .controller,
            title: "Xbox Wireless connected",
            subtitle: "Player 1 · 84% · XInput",
            actionLabel: "Setup",
            now: t0
        ) {
            actionFired = true
        }
        center.triggerAction(for: setupToast.id)
        XCTAssertTrue(actionFired)
        XCTAssertFalse(center.items.contains { $0.id == setupToast.id })

        center.clearAll()
        XCTAssertTrue(center.items.isEmpty)
    }

    @MainActor
    func testAppFlowModelPopupEmissionsForStoreSyncAndLaunch() async {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: games, toastCenter: center, initialBeat: .home)

        model.browseSteamStore()
        XCTAssertEqual(center.items.last?.kind, .store)
        XCTAssertEqual(center.items.last?.title, "Opening Steam Store")

        model.launchGame(games[0])
        XCTAssertEqual(center.items.last?.kind, .launch)
        XCTAssertEqual(center.items.last?.title, "It Takes Two")
        XCTAssertEqual(center.items.last?.subtitle, "Starting game")
        XCTAssertEqual(center.items.last?.actionLabel, "Stop")
        XCTAssertEqual(center.items.last?.launchMetadata?.phase, .starting)

        model.triggerLibrarySync(durationMs: 30)
        try? await Task.sleep(for: .milliseconds(70))
        XCTAssertFalse(model.isLibrarySyncing)
        XCTAssertEqual(center.items.last?.kind, .sync)
        XCTAssertEqual(center.items.last?.title, "Library synced")
        XCTAssertEqual(center.items.last?.subtitle, "12 Steam games up to date")
    }

    // MARK: - 13. Locked Card 01: 6 MIT Hardware Controller Vectors, Battery & Connection Symbols

    func testAllSixHardwareControllerVectorBoundsAndAspectSizing() {
        XCTAssertEqual(HardwareControllerKind.allCases.count, 6)

        let expectedNames: [HardwareControllerKind: String] = [
            .xbox: "Xbox Wireless",
            .dualsense: "DualSense",
            .ds4: "DualShock 4",
            .switchPro: "Switch Pro",
            .joycon: "Switch Joy-Con",
            .generic: "Game Controller"
        ]

        for kind in HardwareControllerKind.allCases {
            XCTAssertEqual(kind.displayName, expectedNames[kind])

            let spec = HardwareControllerGeometry.spec(for: kind)
            XCTAssertFalse(spec.fillPaths.isEmpty, "\(kind) must have fill paths")
            XCTAssertFalse(spec.cutoutPaths.isEmpty, "\(kind) must have transparent cutout paths")

            let fillRect = spec.fillBoundingRect
            let cutRect = spec.cutoutBoundingRect
            XCTAssertFalse(fillRect.isEmpty)
            XCTAssertFalse(cutRect.isEmpty)

            // Every vector fits cleanly within its declared SVG viewBox bounds
            XCTAssertGreaterThanOrEqual(fillRect.minX, -2.0)
            XCTAssertGreaterThanOrEqual(fillRect.minY, -2.0)
            XCTAssertLessThanOrEqual(fillRect.maxX, spec.viewBoxSize.width + 2.0)
            XCTAssertLessThanOrEqual(fillRect.maxY, spec.viewBoxSize.height + 2.0)

            // Cutouts lie within the shell footprint
            XCTAssertGreaterThan(cutRect.minX, fillRect.minX - 1.0)
            XCTAssertLessThan(cutRect.maxX, fillRect.maxX + 1.0)
            XCTAssertGreaterThan(cutRect.minY, fillRect.minY - 1.0)
            XCTAssertLessThan(cutRect.maxY, fillRect.maxY + 1.0)

            // Proportional sizing inside 38x38 Ring Timer
            let ringSize = kind.ringIconSize(baseWidth: 23.0)
            if kind == .joycon {
                XCTAssertEqual(ringSize.width, 23.0 * 0.84, accuracy: 1e-4)
                XCTAssertEqual(ringSize.height, 23.0 * 0.94, accuracy: 1e-4)
            } else {
                XCTAssertEqual(ringSize.width, 23.0, accuracy: 1e-4)
                XCTAssertEqual(ringSize.height, 23.0 * 0.72, accuracy: 1e-4)
            }
        }
    }

    func testBatteryProportionalFillAndLowBatteryThreshold() {
        // Endpoints & midpoint linear mapping (4...100% -> 1.8...16.5)
        XCTAssertEqual(BatteryGlyphMath.fillWidth(for: 0), 1.8, accuracy: 1e-4)
        XCTAssertEqual(BatteryGlyphMath.fillWidth(for: 4), 1.8, accuracy: 1e-4)
        XCTAssertEqual(BatteryGlyphMath.fillWidth(for: 52), 9.15, accuracy: 1e-4)
        XCTAssertEqual(BatteryGlyphMath.fillWidth(for: 100), 16.5, accuracy: 1e-4)
        XCTAssertEqual(BatteryGlyphMath.fillWidth(for: 140), 16.5, accuracy: 1e-4)

        // Low battery threshold (<20% wireless only; USB-C charging suppresses low-battery warning)
        XCTAssertTrue(BatteryGlyphMath.isLowBattery(percent: 19, isCharging: false))
        XCTAssertTrue(BatteryGlyphMath.isLowBattery(percent: 14, isCharging: false))
        XCTAssertFalse(BatteryGlyphMath.isLowBattery(percent: 20, isCharging: false))
        XCTAssertFalse(BatteryGlyphMath.isLowBattery(percent: 84, isCharging: false))
        XCTAssertFalse(BatteryGlyphMath.isLowBattery(percent: 14, isCharging: true))
        XCTAssertFalse(BatteryGlyphMath.isLowBattery(percent: 5, isCharging: true))
    }

    @MainActor
    func testCard01ControllerSanitizationAndWarningState() {
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: [], toastCenter: center, initialBeat: .home)

        model.notifyControllerConnected(controller: .xbox, batteryPercent: 84, connection: .bluetooth)
        let xboxCard = center.items.last
        XCTAssertEqual(xboxCard?.title, "Xbox Wireless")
        XCTAssertEqual(xboxCard?.subtitle, "84%")
        XCTAssertEqual(xboxCard?.actionLabel, "Setup")
        XCTAssertEqual(xboxCard?.isWarning, false)
        XCTAssertEqual(xboxCard?.controllerMetadata?.separator, .besideTitle)
        XCTAssertEqual(xboxCard?.controllerMetadata?.batteryPercent, 84)

        // Verify zero protocol/slot/transport jargon leaks into consumer copy
        let forbiddenTokens = ["XInput", "HID", "P1", "P2", "Bluetooth", "USB-C"]
        for token in forbiddenTokens {
            XCTAssertFalse(xboxCard?.title.contains(token) == true)
            XCTAssertFalse(xboxCard?.subtitle.contains(token) == true)
        }

        // Low battery wireless triggers coral warning ring
        let lowWireless = center.enqueueController(controller: .switchPro, batteryPercent: 14, connection: .bluetooth)
        XCTAssertTrue(lowWireless.isWarning)
        XCTAssertTrue(lowWireless.controllerMetadata?.isLowBattery == true)
        XCTAssertEqual(lowWireless.subtitle, "14%")
        XCTAssertEqual(lowWireless.controllerMetadata?.separator, .besideTitle)

        // USB-C wired omits battery readout completely and never triggers low-battery coral warning
        let wiredCard = center.enqueueController(controller: .dualsense, batteryPercent: 14, connection: .usbC)
        XCTAssertFalse(wiredCard.isWarning)
        XCTAssertTrue(wiredCard.controllerMetadata?.isWired == true)
        XCTAssertNil(wiredCard.controllerMetadata?.batteryPercent)
        XCTAssertFalse(wiredCard.controllerMetadata?.isLowBattery == true)
        XCTAssertEqual(wiredCard.subtitle, "Connected")
        XCTAssertEqual(wiredCard.controllerMetadata?.separator, .besideTitle)

        // Tapping Setup opens Controllers panel and dismisses popup
        XCTAssertFalse(model.isControllersPanelOpen)
        if let id = xboxCard?.id {
            center.triggerAction(for: id)
        }
        XCTAssertTrue(model.isControllersPanelOpen)
    }

    // MARK: - 14. Locked Card 02: Progress & Shaders (Artwork Ring + Play / Restart CTA)

    func testCard02ProgressClampingTitlesAndSanitization() {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let itTakesTwo = games[0]
        let hollowKnight = games[2]

        // Clamping below 0
        let under = ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: -0.35)
        XCTAssertEqual(under.progress, 0.0, accuracy: 1e-6)
        XCTAssertFalse(under.isComplete)
        XCTAssertEqual(under.percentText, "0%")
        XCTAssertEqual(under.displayTitle, "Preparing shaders")
        XCTAssertEqual(under.doneActionLabel, "Play")
        XCTAssertTrue(under.usesGameArtwork)

        // Mid-progress (68%)
        let mid = ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 0.68)
        XCTAssertEqual(mid.progress, 0.68, accuracy: 1e-6)
        XCTAssertFalse(mid.isComplete)
        XCTAssertEqual(mid.percentText, "68%")
        XCTAssertEqual(mid.displayTitle, "Preparing shaders")

        // Near-completion never falsely prints 100% before completion
        let almost = ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 0.996)
        XCTAssertFalse(almost.isComplete)
        XCTAssertEqual(almost.percentText, "99%")

        // Over 1.0 clamps cleanly to 1.0 and marks complete
        let overShaders = ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 1.45)
        XCTAssertEqual(overShaders.progress, 1.0, accuracy: 1e-6)
        XCTAssertTrue(overShaders.isComplete)
        XCTAssertEqual(overShaders.percentText, "100%")
        XCTAssertEqual(overShaders.displayTitle, "Shaders ready")
        XCTAssertEqual(overShaders.doneActionLabel, "Play")

        // Install task titles & Play action
        let installActive = ProgressToastMetadata(task: .install, game: hollowKnight, progress: 0.42)
        XCTAssertEqual(installActive.displayTitle, "Installing")
        XCTAssertEqual(installActive.subject, "Hollow Knight")
        XCTAssertEqual(installActive.percentText, "42%")
        XCTAssertTrue(installActive.usesGameArtwork)

        let installDone = ProgressToastMetadata(task: .install, game: hollowKnight, progress: 1.0)
        XCTAssertEqual(installDone.displayTitle, "Installed")
        XCTAssertEqual(installDone.doneActionLabel, "Play")

        // Update task uses BrandIconView (gameCover forced nil) and Restart action
        let updateActive = ProgressToastMetadata(
            task: .update,
            subject: "Version 1.2",
            progress: 0.74,
            gameCover: itTakesTwo.cover
        )
        XCTAssertEqual(updateActive.displayTitle, "Updating SteaMetal")
        XCTAssertEqual(updateActive.subject, "Version 1.2")
        XCTAssertNil(updateActive.gameCover)
        XCTAssertFalse(updateActive.usesGameArtwork)
        XCTAssertEqual(updateActive.doneActionLabel, "Restart")

        let updateDone = ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 1.0)
        XCTAssertEqual(updateDone.displayTitle, "Up to date")
        XCTAssertEqual(updateDone.doneActionLabel, "Restart")

        // Zero telemetry jargon or middots survive subject sanitization
        let dirty = ProgressToastMetadata(
            task: .shaders,
            subject: "It Takes Two · DXMT · Metal cache · 412/640",
            progress: 0.50,
            gameCover: itTakesTwo.cover
        )
        XCTAssertEqual(dirty.subject, "It Takes Two")
        let forbidden = ["DXMT", "Metal cache", "412/640", "·"]
        for token in forbidden {
            XCTAssertFalse(dirty.subject.contains(token))
            XCTAssertFalse(dirty.displayTitle.contains(token))
            XCTAssertFalse(overShaders.displayTitle.contains(token))
            XCTAssertFalse(installDone.displayTitle.contains(token))
            XCTAssertFalse(updateDone.displayTitle.contains(token))
        }
    }

    @MainActor
    func testCard02UpsertProgressInPlaceAndActionLifecycle() {
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: games, toastCenter: center, initialBeat: .home)

        let progressID = UUID()
        var restarted = false

        // 1. Initial push at 20%: creates one slot, pauses auto-dismiss, no CTA yet
        let first = center.upsertProgressToast(
            id: progressID,
            metadata: ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 0.20)
        ) {
            restarted = true
        }
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(first.id, progressID)
        XCTAssertEqual(first.title, "Updating SteaMetal")
        XCTAssertEqual(first.subtitle, "Version 1.2")
        XCTAssertNil(first.actionLabel)
        XCTAssertTrue(first.isPaused)
        XCTAssertFalse(first.shouldAutoDismiss)

        // 2. Incremental push at 68%: updates same slot in place with zero duplication
        let mid = center.upsertProgressToast(
            id: progressID,
            metadata: ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 0.68)
        )
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(mid.id, progressID)
        XCTAssertEqual(mid.progressMetadata?.percentText, "68%")
        XCTAssertNil(mid.actionLabel)
        XCTAssertFalse(mid.shouldAutoDismiss)

        // 3. Completion push at 100%: flips title to Up to date, reveals Restart CTA, enables auto-dismiss
        let done = center.upsertProgressToast(
            id: progressID,
            metadata: ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 1.0)
        )
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(done.id, progressID)
        XCTAssertEqual(done.title, "Up to date")
        XCTAssertEqual(done.actionLabel, "Restart")
        XCTAssertTrue(done.shouldAutoDismiss)
        XCTAssertFalse(done.isPaused)

        // 4. Tapping Restart fires previously registered callback and dismisses card immediately
        center.triggerAction(for: progressID)
        XCTAssertTrue(restarted)
        XCTAssertTrue(center.items.isEmpty)

        // 5. RootFlowView helper notifies game shader progress and wires default Play launch action
        let shaderID = UUID()
        model.notifyProgress(id: shaderID, task: .shaders, game: games[0], progress: 0.68)
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(center.items.first?.title, "Preparing shaders")
        model.notifyProgress(id: shaderID, task: .shaders, game: games[0], progress: 1.0)
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(center.items.first?.title, "Shaders ready")
        XCTAssertEqual(center.items.first?.actionLabel, "Play")
    }

    // MARK: - 15. Locked Card 03: Game Launch (Coral Stop + Artwork Sweep)

    @MainActor
    func testCard03LaunchInPlaceTransitionConsumerCopyAndCoralStopTokens() {
        // Verify exact Coral Stop styling tokens
        XCTAssertEqual(SteamNavyPopupSpec.warningAccentHex, 0xF26D78)
        XCTAssertEqual(SteamNavyPopupSpec.coralStopFillOpacity, 0.18, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.coralStopHoverOpacity, 0.28, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.coralStopInkHex, 0xFF9BA3)
        XCTAssertEqual(SteamNavyPopupSpec.launchCTAHeight, 30.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.launchCTAHorizontalPadding, 14.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.launchOrbitArcFraction, 0.33, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.launchOrbitDuration, 1.35, accuracy: 1e-6)

        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: games, toastCenter: center, initialBeat: .home)

        let launchID = UUID()
        var stopped = false

        // 1. Starting phase: orbiting arc, auto-dismiss paused, Coral Stop button visible
        let starting = model.notifyGameLaunching(id: launchID, game: games[0], phase: .starting) {
            stopped = true
        }
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(starting.id, launchID)
        XCTAssertEqual(starting.kind, .launch)
        XCTAssertEqual(starting.title, "It Takes Two")
        XCTAssertEqual(starting.subtitle, "Starting game")
        XCTAssertEqual(starting.actionLabel, "Stop")
        XCTAssertEqual(starting.launchMetadata?.phase, .starting)
        XCTAssertEqual(starting.launchMetadata?.gameID, 1426210)
        XCTAssertFalse(starting.shouldAutoDismiss)

        // 2. Transition in-place to running: no duplicate slot, subtitle flips to Now playing, settled 100% ring
        let running = model.notifyGameLaunching(id: launchID, game: games[0], phase: .running)
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(running.id, launchID)
        XCTAssertEqual(running.title, "It Takes Two")
        XCTAssertEqual(running.subtitle, "Now playing")
        XCTAssertEqual(running.actionLabel, "Stop")
        XCTAssertEqual(running.launchMetadata?.phase, .running)
        XCTAssertEqual(running.progress ?? 0, 1.0, accuracy: 1e-6)
        XCTAssertTrue(running.shouldAutoDismiss)

        // 3. Consumer-clean copy check: zero telemetry jargon or middots
        let sanitized = LaunchToastMetadata(
            gameTitle: "Hades II · DXMT + MSync · 120 FPS · 1440p",
            gameID: 1145350,
            phase: .starting
        )
        XCTAssertEqual(sanitized.gameTitle, "Hades II")
        XCTAssertEqual(sanitized.gameCover.motif, .hades2)
        let forbidden = ["DXMT", "MSync", "FPS", "1080p", "1440p", "·"]
        for token in forbidden {
            XCTAssertFalse(sanitized.gameTitle.contains(token))
            XCTAssertFalse(sanitized.subtitle.contains(token))
            XCTAssertFalse(running.title.contains(token))
            XCTAssertFalse(running.subtitle.contains(token))
        }

        // 4. Tapping Coral Stop fires callback and dismisses immediately
        center.triggerAction(for: launchID)
        XCTAssertTrue(stopped)
        XCTAssertTrue(center.items.isEmpty)
    }

    // MARK: - 16. Locked Card 04: Library Synced (Steam Crest, No Tick, Quiet X)

    @MainActor
    func testCard04SyncEventsSingularPluralNoMiddotAndSteamCrestBounds() {
        // 1. Official Valve 64x64 Steam Crest geometry bounds and tokens
        XCTAssertEqual(SteamNavyPopupSpec.syncCrestSize, 20.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.syncDismissBaseOpacity, 0.56, accuracy: 1e-6)

        let discRect = OfficialSteamLogoGeometry.discPath.boundingRect
        let armRect = OfficialSteamLogoGeometry.armPath.boundingRect
        XCTAssertEqual(discRect.width, 64.0, accuracy: 0.5)
        XCTAssertEqual(discRect.height, 64.0, accuracy: 0.5)
        XCTAssertGreaterThan(armRect.width, 50.0)
        XCTAssertGreaterThan(armRect.height, 40.0)
        XCTAssertGreaterThanOrEqual(armRect.minX, -0.5)
        XCTAssertLessThanOrEqual(armRect.maxX, 64.5)
        XCTAssertGreaterThanOrEqual(armRect.minY, 0.0)
        XCTAssertLessThanOrEqual(armRect.maxY, 64.0)

        // 2. All 3 SyncToastEvent copy rules (including singular vs plural)
        let singular = SyncToastMetadata(event: .library(gameCount: 1))
        XCTAssertEqual(singular.title, "Library synced")
        XCTAssertEqual(singular.subtitle, "1 Steam game up to date")

        let plural = SyncToastMetadata(event: .library(gameCount: 12))
        XCTAssertEqual(plural.title, "Library synced")
        XCTAssertEqual(plural.subtitle, "12 Steam games up to date")

        let zero = SyncToastMetadata(event: .library(gameCount: 0))
        XCTAssertEqual(zero.subtitle, "0 Steam games up to date")

        let newGame = SyncToastMetadata(event: .newGame(title: "Hades II"))
        XCTAssertEqual(newGame.title, "New game found")
        XCTAssertEqual(newGame.subtitle, "Hades II added to library")

        let cloudSaves = SyncToastMetadata(event: .cloudSaves(gameTitle: "It Takes Two"))
        XCTAssertEqual(cloudSaves.title, "Cloud saves synced")
        XCTAssertEqual(cloudSaves.subtitle, "It Takes Two up to date")

        // 3. Zero middots survive copy sanitization and zero CTA button replaces quiet X
        let sanitizedNew = SyncToastMetadata(event: .newGame(title: "Hollow Knight · 9.2 GB"))
        XCTAssertEqual(sanitizedNew.subtitle, "Hollow Knight added to library")

        for meta in [singular, plural, zero, newGame, cloudSaves, sanitizedNew] {
            XCTAssertFalse(meta.title.contains("·"))
            XCTAssertFalse(meta.subtitle.contains("·"))
        }

        // 4. RootFlowView notifyLibrarySynced helper enqueues Card 04 cleanly with nil actionLabel (quiet X)
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: games, toastCenter: center, initialBeat: .home)

        let item = model.notifyLibrarySynced()
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(item.kind, .sync)
        XCTAssertEqual(item.title, "Library synced")
        XCTAssertEqual(item.subtitle, "12 Steam games up to date")
        XCTAssertNil(item.actionLabel)
        XCTAssertNotNil(item.syncMetadata)
        XCTAssertTrue(item.shouldAutoDismiss)

        let cloudItem = model.notifyLibrarySynced(event: .cloudSaves(gameTitle: "It Takes Two"))
        XCTAssertEqual(cloudItem.title, "Cloud saves synced")
        XCTAssertEqual(cloudItem.subtitle, "It Takes Two up to date")
        XCTAssertNil(cloudItem.actionLabel)
    }

    // MARK: - 17. Locked Card 05: Battery Low (Coral Controller + Quiet X)

    @MainActor
    func testCard05BatteryLowClampingCriticalCopyWarningAndZeroSetupCTA() {
        XCTAssertEqual(SteamNavyPopupSpec.batteryLowDuration, 4.8, accuracy: 1e-6)

        // Clamping lower bound (<= 0 -> 1%, critical)
        let under = BatteryLowToastMetadata(controller: .joycon, batteryPercent: -4)
        XCTAssertEqual(under.batteryPercent, 1)
        XCTAssertTrue(under.isCritical)
        XCTAssertEqual(under.displayTitle, "Switch Joy-Con")
        XCTAssertEqual(under.remainingLabel, "1% left")

        // Critical threshold boundary: 5% -> left, 6% -> remaining
        let atFive = BatteryLowToastMetadata(controller: .dualsense, batteryPercent: 5)
        XCTAssertTrue(atFive.isCritical)
        XCTAssertEqual(atFive.remainingLabel, "5% left")

        let atSix = BatteryLowToastMetadata(controller: .dualsense, batteryPercent: 6)
        XCTAssertFalse(atSix.isCritical)
        XCTAssertEqual(atSix.remainingLabel, "6% remaining")

        // Standard low battery (15%) and upper clamp (>= 20 -> 19%)
        let standard = BatteryLowToastMetadata(controller: .xbox, batteryPercent: 15)
        XCTAssertFalse(standard.isCritical)
        XCTAssertEqual(standard.displayTitle, "Xbox Wireless")
        XCTAssertEqual(standard.remainingLabel, "15% remaining")

        let over = BatteryLowToastMetadata(controller: .switchPro, batteryPercent: 64)
        XCTAssertEqual(over.batteryPercent, 19)
        XCTAssertFalse(over.isCritical)
        XCTAssertEqual(over.remainingLabel, "19% remaining")

        // RootFlowView helper + PopupToastCenter presentBatteryLowToast: coral warning, 4.8s, zero Setup CTA, zero middot/jargon
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: [], toastCenter: center, initialBeat: .home)

        let lowToast = model.notifyControllerBatteryLow(controller: .xbox, batteryPercent: 15)
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(lowToast.kind, .warning)
        XCTAssertTrue(lowToast.isWarning)
        XCTAssertEqual(lowToast.duration, 4.8, accuracy: 1e-6)
        XCTAssertEqual(lowToast.title, "Xbox Wireless")
        XCTAssertEqual(lowToast.subtitle, "15% remaining")
        XCTAssertNil(lowToast.actionLabel)
        XCTAssertNotNil(lowToast.batteryLowMetadata)
        XCTAssertTrue(lowToast.shouldAutoDismiss)

        let critToast = model.notifyControllerBatteryLow(controller: .joycon, batteryPercent: 4)
        XCTAssertEqual(critToast.title, "Switch Joy-Con")
        XCTAssertEqual(critToast.subtitle, "4% left")
        XCTAssertNil(critToast.actionLabel)
        XCTAssertTrue(critToast.isWarning)

        let forbidden = ["Setup", "XInput", "P1", "P2", "·"]
        for toast in [lowToast, critToast] {
            for token in forbidden {
                XCTAssertFalse(toast.title.contains(token))
                XCTAssertFalse(toast.subtitle.contains(token))
            }
        }
    }

    // MARK: - 18. Locked Card 06: Steam Offline (Solid Cut Cloud + Soft Retry)

    @MainActor
    func testCard06OfflineReasonsSolidCutBoundsCoralWarningAndSoftRetryTokens() {
        // 1. Exact Soft Retry and Card 06 timing/geometry tokens
        XCTAssertEqual(SteamNavyPopupSpec.offlineDuration, 5.2, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.offlineCloudSize, 21.5, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryFillOpacity, 0.13, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryHoverOpacity, 0.21, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHeight, 30.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHorizontalPadding, 14.0, accuracy: 1e-6)

        // 2. Solid Cut sculpted cloud and slash bounds in 0...24 viewBox
        let cloudBounds = SolidCutCloudGeometry.cloudPath.boundingRect
        XCTAssertEqual(cloudBounds.minX, 2.35, accuracy: 0.05)
        XCTAssertEqual(cloudBounds.maxX, 21.5, accuracy: 0.05)
        XCTAssertEqual(cloudBounds.minY, 5.1, accuracy: 0.05)
        XCTAssertEqual(cloudBounds.maxY, 18.25, accuracy: 0.05)

        let knockoutBounds = SolidCutCloudGeometry.knockoutPath.boundingRect
        XCTAssertEqual(knockoutBounds.minX, 4.5, accuracy: 0.01)
        XCTAssertEqual(knockoutBounds.maxX, 19.5, accuracy: 0.01)
        XCTAssertEqual(SolidCutCloudGeometry.knockoutStrokeWidth, 3.7, accuracy: 1e-6)

        let slashBounds = SolidCutCloudGeometry.slashPath.boundingRect
        XCTAssertEqual(slashBounds.minX, 5.15, accuracy: 0.01)
        XCTAssertEqual(slashBounds.maxX, 18.85, accuracy: 0.01)
        XCTAssertEqual(SolidCutCloudGeometry.slashStrokeWidth, 1.75, accuracy: 1e-6)

        // 3. Both OfflineToastReason copy rules (consumer-clean, zero error codes, zero middot)
        let conn = OfflineToastMetadata(reason: .connection)
        XCTAssertEqual(conn.title, "Steam offline")
        XCTAssertEqual(conn.subtitle, "Check your connection")
        XCTAssertEqual(conn.actionLabel, "Retry")

        let saves = OfflineToastMetadata(reason: .cloudSavesPaused)
        XCTAssertEqual(saves.title, "Steam offline")
        XCTAssertEqual(saves.subtitle, "Cloud saves paused")
        XCTAssertEqual(saves.actionLabel, "Retry")

        for meta in [conn, saves] {
            XCTAssertFalse(meta.title.contains("·"))
            XCTAssertFalse(meta.subtitle.contains("·"))
            XCTAssertFalse(meta.subtitle.contains("ERR"))
        }

        // 4. RootFlowView notifySteamOffline helper + PopupToastCenter presentOfflineToast lifecycle
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: [], toastCenter: center, initialBeat: .home)

        var retried = false
        let toast = model.notifySteamOffline(reason: .connection) {
            retried = true
        }
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(toast.kind, .warning)
        XCTAssertTrue(toast.isWarning)
        XCTAssertEqual(toast.duration, 5.2, accuracy: 1e-6)
        XCTAssertEqual(toast.title, "Steam offline")
        XCTAssertEqual(toast.subtitle, "Check your connection")
        XCTAssertEqual(toast.actionLabel, "Retry")
        XCTAssertNotNil(toast.offlineMetadata)
        XCTAssertTrue(toast.shouldAutoDismiss)

        // Tapping Soft Retry fires callback and dismisses toast
        center.triggerAction(for: toast.id)
        XCTAssertTrue(retried)
        XCTAssertTrue(center.items.isEmpty)
    }

    // MARK: - 19. Locked Card 07: Launch Failed (Art Coral Ring + Soft Retry)

    @MainActor
    func testCard07LaunchFailedReasonsArtworkResolutionCoralWarningAndSoftRetry() {
        XCTAssertEqual(SteamNavyPopupSpec.launchFailedDuration, 5.2, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryFillOpacity, 0.13, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryHoverOpacity, 0.21, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHeight, 30.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHorizontalPadding, 14.0, accuracy: 1e-6)

        // 1. Both LaunchFailureReason copy strings & automatic GameCoverSpec resolution by AppID
        let couldNot = LaunchFailedToastMetadata(
            gameTitle: "It Takes Two",
            gameID: 1426210,
            reason: .couldNotLaunch
        )
        XCTAssertEqual(couldNot.gameTitle, "It Takes Two")
        XCTAssertEqual(couldNot.subtitle, "Couldn't launch")
        XCTAssertEqual(couldNot.actionLabel, "Retry")
        XCTAssertEqual(couldNot.gameCover.motif, .itTakesTwo)

        let closed = LaunchFailedToastMetadata(
            gameTitle: "Hades II · DXMT · Wine error 0xC0000005",
            gameID: 1145350,
            reason: .closedUnexpectedly
        )
        XCTAssertEqual(closed.gameTitle, "Hades II")
        XCTAssertEqual(closed.subtitle, "Closed unexpectedly")
        XCTAssertEqual(closed.actionLabel, "Retry")
        XCTAssertEqual(closed.gameCover.motif, .hades2)

        let forbidden = ["DXMT", "Wine", "0x", "ERR", "·"]
        for meta in [couldNot, closed] {
            for token in forbidden {
                XCTAssertFalse(meta.gameTitle.contains(token))
                XCTAssertFalse(meta.subtitle.contains(token))
            }
        }

        // 2. RootFlowView notifyLaunchFailed + PopupToastCenter presentLaunchFailedToast lifecycle
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: games, toastCenter: center, initialBeat: .home)

        var retried = false
        let failedToast = model.notifyLaunchFailed(game: games[2], reason: .couldNotLaunch) {
            retried = true
        }
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(failedToast.kind, .warning)
        XCTAssertTrue(failedToast.isWarning)
        XCTAssertEqual(failedToast.duration, 5.2, accuracy: 1e-6)
        XCTAssertEqual(failedToast.title, "Hollow Knight")
        XCTAssertEqual(failedToast.subtitle, "Couldn't launch")
        XCTAssertEqual(failedToast.actionLabel, "Retry")
        XCTAssertEqual(failedToast.launchFailedMetadata?.gameCover.motif, .hollowKnight)
        XCTAssertTrue(failedToast.shouldAutoDismiss)

        // Tapping Soft Retry triggers retry handler and dismisses card
        center.triggerAction(for: failedToast.id)
        XCTAssertTrue(retried)
        XCTAssertTrue(center.items.isEmpty)
    }

    // MARK: - 20. Locked Card 08: Sign in Again (Steam Coral + Soft Sign in)

    @MainActor
    func testCard08SessionExpiredReasonsCoralWarningAndSoftSignInTokens() {
        XCTAssertEqual(SteamNavyPopupSpec.sessionExpiredDuration, 5.6, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.syncCrestSize, 20.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryFillOpacity, 0.13, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryHoverOpacity, 0.21, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHeight, 30.0, accuracy: 1e-6)
        XCTAssertEqual(SteamNavyPopupSpec.softRetryCTAHorizontalPadding, 14.0, accuracy: 1e-6)

        // 1. Both SessionExpiredReason copy strings (consumer-clean, zero OAuth/token/HTTP jargon, zero middot)
        let expired = SessionExpiredToastMetadata(reason: .expired)
        XCTAssertEqual(expired.title, "Sign in again")
        XCTAssertEqual(expired.subtitle, "Your Steam session expired")
        XCTAssertEqual(expired.actionLabel, "Sign in")

        let confirm = SessionExpiredToastMetadata(reason: .confirmInApp)
        XCTAssertEqual(confirm.title, "Sign in again")
        XCTAssertEqual(confirm.subtitle, "Confirm in Steam app")
        XCTAssertEqual(confirm.actionLabel, "Sign in")

        let forbidden = ["OAuth", "token", "401", "HTTP", "·"]
        for meta in [expired, confirm] {
            for token in forbidden {
                XCTAssertFalse(meta.title.contains(token))
                XCTAssertFalse(meta.subtitle.contains(token))
            }
        }

        // 2. RootFlowView notifySessionExpired + PopupToastCenter presentSessionExpiredToast lifecycle
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(games: [], toastCenter: center, initialBeat: .home)

        var signInTapped = false
        let toast = model.notifySessionExpired(reason: .expired) {
            signInTapped = true
        }
        XCTAssertEqual(center.items.count, 1)
        XCTAssertEqual(toast.kind, .warning)
        XCTAssertTrue(toast.isWarning)
        XCTAssertEqual(toast.duration, 5.6, accuracy: 1e-6)
        XCTAssertEqual(toast.title, "Sign in again")
        XCTAssertEqual(toast.subtitle, "Your Steam session expired")
        XCTAssertEqual(toast.actionLabel, "Sign in")
        XCTAssertNotNil(toast.sessionExpiredMetadata)
        XCTAssertTrue(toast.shouldAutoDismiss)

        // Tapping Soft Sign in triggers callback and dismisses card
        center.triggerAction(for: toast.id)
        XCTAssertTrue(signInTapped)
        XCTAssertTrue(center.items.isEmpty)
    }

    // MARK: - 21. Locked Controllers Side Drawer + Native Dual Stream Empty State

    func testNativeDualStreamOrdersSizingAndZeroSeamModuloMath() {
        // Both rows contain all 6 unique authentic MIT hardware controller kinds in distinct orders
        let topOrder = NativeDualStreamMath.topRowOrder
        let bottomOrder = NativeDualStreamMath.bottomRowOrder
        XCTAssertEqual(topOrder.count, 6)
        XCTAssertEqual(bottomOrder.count, 6)
        XCTAssertEqual(Set(topOrder), Set(HardwareControllerKind.allCases))
        XCTAssertEqual(Set(bottomOrder), Set(HardwareControllerKind.allCases))
        XCTAssertNotEqual(topOrder, bottomOrder)
        XCTAssertEqual(bottomOrder, [.switchPro, .generic, .dualsense, .joycon, .xbox, .ds4])

        // Exact locked geometry, opacity, and duration tokens
        XCTAssertEqual(NativeDualStreamMath.topIconWidth, 44.0, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.bottomIconWidth, 34.0, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.rowVerticalSpacing, 20.0, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.topRowOpacity, 0.95, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.bottomRowOpacity, 0.88, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.topCycleDuration, 22.0, accuracy: 1e-6)
        XCTAssertEqual(NativeDualStreamMath.bottomCycleDuration, 29.0, accuracy: 1e-6)

        // Exact locked drawer container & header tokens
        XCTAssertEqual(ControllersDrawerSpec.width, 372.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.topInset, 80.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.trailingInset, 18.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.bottomInset, 18.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.cornerRadius, 28.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.darkSurfaceHex, 0x13151B)
        XCTAssertEqual(ControllersDrawerSpec.lightSurfaceHex, 0xFFFFFF)
        XCTAssertEqual(ControllersDrawerSpec.closeGlyphSize, 13.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.closeStrokeWidth, 1.85, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.closeHitTarget, 28.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.closeBaseOpacity, 0.56, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.ctaHeight, 34.0, accuracy: 1e-6)
        XCTAssertEqual(ControllersDrawerSpec.navyBridgeStartHex, 0x1C72E2)
        XCTAssertEqual(ControllersDrawerSpec.navyBridgeEndHex, 0x12459B)

        // Seamless modulo offset math: leftward (0 -> -setWidth) & rightward (-setWidth -> 0)
        let topSetW = NativeDualStreamMath.singleSetWidth(
            count: topOrder.count,
            iconWidth: NativeDualStreamMath.topIconWidth,
            spacing: NativeDualStreamMath.topItemSpacing
        )
        XCTAssertGreaterThan(topSetW, ControllersDrawerSpec.width)

        let leftStart = NativeDualStreamMath.seamlessOffset(elapsed: 0.0, duration: 22.0, setWidth: topSetW, reverse: false)
        let leftMid = NativeDualStreamMath.seamlessOffset(elapsed: 11.0, duration: 22.0, setWidth: topSetW, reverse: false)
        let leftWrap = NativeDualStreamMath.seamlessOffset(elapsed: 22.0, duration: 22.0, setWidth: topSetW, reverse: false)
        let leftNearlyEnd = NativeDualStreamMath.seamlessOffset(elapsed: 21.9999, duration: 22.0, setWidth: topSetW, reverse: false)
        XCTAssertEqual(leftStart, 0.0, accuracy: 1e-6)
        XCTAssertEqual(leftMid, -topSetW * 0.5, accuracy: 1e-4)
        XCTAssertEqual(leftWrap, 0.0, accuracy: 1e-6)
        XCTAssertEqual(leftNearlyEnd, -topSetW, accuracy: 0.05)

        let bottomSetW = NativeDualStreamMath.singleSetWidth(
            count: bottomOrder.count,
            iconWidth: NativeDualStreamMath.bottomIconWidth,
            spacing: NativeDualStreamMath.bottomItemSpacing
        )
        let rightStart = NativeDualStreamMath.seamlessOffset(elapsed: 0.0, duration: 29.0, setWidth: bottomSetW, reverse: true)
        let rightMid = NativeDualStreamMath.seamlessOffset(elapsed: 14.5, duration: 29.0, setWidth: bottomSetW, reverse: true)
        let rightWrap = NativeDualStreamMath.seamlessOffset(elapsed: 29.0, duration: 29.0, setWidth: bottomSetW, reverse: true)
        let rightNearlyEnd = NativeDualStreamMath.seamlessOffset(elapsed: 28.9999, duration: 29.0, setWidth: bottomSetW, reverse: true)
        XCTAssertEqual(rightStart, -bottomSetW, accuracy: 1e-6)
        XCTAssertEqual(rightMid, -bottomSetW * 0.5, accuracy: 1e-4)
        XCTAssertGreaterThan(rightMid, rightStart, "Reverse stream glides smoothly rightward")
        XCTAssertEqual(rightWrap, -bottomSetW, accuracy: 1e-6)
        XCTAssertEqual(rightNearlyEnd, 0.0, accuracy: 0.05)
    }

    @MainActor
    func testControllersDrawerStateBluetoothCallbackAndConsumerCleanCopy() {
        var openedBluetoothSettingsCount = 0
        let center = PopupToastCenter(autoScheduleTimers: false)
        let model = AppFlowModel(
            games: GameLibraryCatalog.defaultGames(resolveLocalArt: false),
            toastCenter: center,
            initialBeat: .home,
            onOpenBluetoothSettings: {
                openedBluetoothSettingsCount += 1
            }
        )

        // Open/close drawer state transitions via alias, toggle, close, and Card 01 Setup action
        XCTAssertFalse(model.isControllerDrawerOpen)
        model.toggleControllersPanel()
        XCTAssertTrue(model.isControllerDrawerOpen)
        model.closeControllersPanel()
        XCTAssertFalse(model.isControllerDrawerOpen)

        model.notifyControllerConnected(controller: .xbox, batteryPercent: 84, connection: .bluetooth)
        if let setupID = center.items.last?.id {
            center.triggerAction(for: setupID)
        }
        XCTAssertTrue(model.isControllerDrawerOpen)

        // Injectable Bluetooth Settings handler fires purely without launching System Settings
        XCTAssertEqual(
            ControllersDrawerSpec.bluetoothSettingsURLString,
            "x-apple.systempreferences:com.apple.BluetoothSettings"
        )
        model.openBluetoothSettings()
        XCTAssertEqual(openedBluetoothSettingsCount, 1)

        // Consumer-clean empty drawer copy: zero HID / XInput / P1 / P2 / middot
        let copyStrings = [
            ControllersDrawerSpec.headerTitle,
            ControllersDrawerSpec.emptyTitle,
            ControllersDrawerSpec.emptySubtitle,
            ControllersDrawerSpec.bluetoothButtonLabel
        ]
        let forbidden = ["HID", "XInput", "P1", "P2", "·"]
        for copy in copyStrings {
            for token in forbidden {
                XCTAssertFalse(copy.contains(token), "\(copy) must not contain \(token)")
            }
        }
        XCTAssertEqual(ControllersDrawerSpec.emptyTitle, "No controller connected")
        XCTAssertEqual(
            ControllersDrawerSpec.emptySubtitle,
            "Supports wireless Bluetooth and wired USB-C controllers natively."
        )
        XCTAssertEqual(ControllersDrawerSpec.bluetoothButtonLabel, "Bluetooth Settings")
    }

    // MARK: - 22. Pure Native Swift Engine, Quickselect Frametime Ring, Log Ring & Zero-Fork GPU Guard

    func testFrametimeRingProfilerQuickselectMatchesExactSortAndFiltersLoadingPauses() {
        let profiler = FrametimeRingProfiler(capacityPowerOfTwo: 512)
        var rawMicros: [UInt32] = []
        for i in 0..<400 {
            let us: UInt32 = (i % 40 == 0) ? 28_500 : UInt32(15_800 + (i * 37) % 1_900)
            rawMicros.append(us)
            profiler.record(frametimeMicros: us, width: 1920, height: 1080)
        }
        // Loading stall (>500ms) and bogus (<0.2ms) must be filtered out
        profiler.record(frametimeMicros: 900_000)
        profiler.record(frametimeMicros: 50)

        let m = profiler.computeMetrics()
        XCTAssertEqual(m.sampleCount, 400)
        XCTAssertEqual(m.stutterCount, 10)
        XCTAssertEqual(m.renderResolutionLabel, "1920x1080")

        let sorted = rawMicros.sorted()
        let expectedP50 = Double(sorted[Int((399.0 * 0.50).rounded())]) / 1000.0
        let expectedP99 = Double(sorted[Int((399.0 * 0.99).rounded())]) / 1000.0
        XCTAssertEqual(m.p50Ms, expectedP50, accuracy: 0.002)
        XCTAssertEqual(m.p99Ms, expectedP99, accuracy: 0.002)
        XCTAssertGreaterThan(m.avgFps, 50.0)
        XCTAssertGreaterThan(m.low1PctFps, 30.0)
    }

    func testSteaMetalLogStoreRingWrapFilteringAndPlainTextExport() {
        let store = SteaMetalLogStore(capacityPowerOfTwo: 16)
        for i in 0..<24 {
            store.append(
                level: i % 5 == 0 ? .warning : .info,
                category: i % 2 == 0 ? .metal : .engine,
                message: "Event \(i) DXMT shader pipeline"
            )
        }
        // Capacity capped cleanly at 16 (zero unbounded memory growth)
        XCTAssertEqual(store.count, 16)
        let metalOnly = store.entries(category: .metal, query: "shader")
        XCTAssertEqual(metalOnly.count, 8)
        let warnings = store.entries(minimumLevel: .warning)
        XCTAssertGreaterThanOrEqual(warnings.count, 3)

        let exported = store.exportPlainText()
        XCTAssertTrue(exported.contains("# SteaMetal Runtime Log (16 entries)"))
        XCTAssertTrue(exported.contains("[Metal]"))
    }

    func testNativeGpuGuardDenylistProtectsSystemMessagingAndAllowlistsBrowserGpuOnly() {
        let protected = [
            "/Applications/WhatsApp.app/Contents/MacOS/WhatsApp",
            "/tmp/.waconnect/waconnect-server",
            "/System/Library/PrivateFrameworks/SkyLight.framework/Resources/WindowServer -daemon",
            "/Applications/Antigravity.app/Contents/Frameworks/Antigravity Helper --type=gpu-process",
            "/opt/wine/bin/wine64 ItTakesTwo.exe"
        ]
        for cmd in protected {
            XCTAssertTrue(NativeGpuGuard.isProtected(commandLowercased: cmd.lowercased()))
            XCTAssertNil(NativeGpuGuard.classifySafeGpuHog(commandLowercased: cmd.lowercased()))
        }

        let chromeGpu = "/Applications/Google Chrome.app/Contents/Frameworks/Google Chrome Helper.app/Contents/MacOS/Google Chrome Helper --type=gpu-process"
        let match = NativeGpuGuard.classifySafeGpuHog(commandLowercased: chromeGpu.lowercased())
        XCTAssertEqual(match?.appName, "Chrome")
        XCTAssertEqual(match?.role, "GPU")
    }

    func testNativeSwiftEngineRegeditPayloadAndLaunchPlanEnv() {
        let reg = SteaMetalNativeEngine.buildPrefixInitReg()
        XCTAssertTrue(reg.hasPrefix("REGEDIT4\r\n\r\n"))
        XCTAssertTrue(reg.contains("[HKEY_LOCAL_MACHINE\\System\\CurrentControlSet\\Services\\winebus]"))
        let valueLines = reg.split(separator: "\r\n").filter { $0.hasPrefix("\"") && $0.contains("=") }
        XCTAssertEqual(valueLines.count, 13)

        let paths = SteaMetalRuntimePaths.discover(homeDirectory: URL(fileURLWithPath: "/tmp/steametal_test_home"))
        let plan = SteaMetalNativeEngine.buildLaunchPlan(
            paths: paths,
            config: SteaMetalLaunchConfig(appID: "1426210", mode: .dxmt, targetFPS: 60, metalFXScale: 1.35, enableHUD: true),
            gameArguments: ["ItTakesTwo.exe"]
        )
        XCTAssertEqual(plan.environment["WINEMSYNC"], "1")
        XCTAssertEqual(plan.environment["ROSETTA_ADVERTISE_AVX"], "1")
        XCTAssertEqual(plan.environment["MTL_SHADER_VALIDATION"], "0")
        XCTAssertEqual(plan.environment["DXMT_METALFX_SPATIAL_SWAPCHAIN"], "1")
        XCTAssertTrue(plan.environment["DXMT_CONFIG"]?.contains("1.35") == true)
        XCTAssertEqual(plan.environment["MTL_HUD_ENABLED"], "1")
    }

    func testAppleSiliconTelemetrySamplerReturnsBoundedRealMetrics() {
        let sampler = AppleSiliconTelemetrySampler()
        let snap = sampler.sample(includeWineProcessScan: false)
        XCTAssertGreaterThanOrEqual(snap.gpuPercent, 0.0)
        XCTAssertLessThanOrEqual(snap.gpuPercent, 100.0)
        XCTAssertGreaterThan(snap.memoryTotalGB, 4.0)
        XCTAssertGreaterThan(snap.metalWorkingSetMaxGB, 1.0)
    }

    // MARK: - 23. Pre-Install Playability Engine (5 Optimization Loops)

    func testPlayabilityEngineFiveOptimizationLoopsAcrossMacTiersAndAntiCheat() {
        let m4Base16 = MacHardwareSpec.presetM4Base16GB(availableStorageGB: 140)
        let m1Base8 = MacHardwareSpec.presetM1Base8GB(availableStorageGB: 60)
        let m4Max64 = MacHardwareSpec.presetM4Max64GB(availableStorageGB: 512)
        let lowDiskM4 = MacHardwareSpec.presetM4Base16GB(availableStorageGB: 12)

        // Loop 2: Kernel Anti-Cheat hard-blocks BEFORE wasting 75 GB download
        let apexProfile = GameHardwareRequirementProfile(
            appID: "1172470", title: "Apex Legends",
            graphicsAPI: .dx11, antiCheat: .kernelEAC,
            installSizeGB: 75.0, estimatedWorkingSetGB: 8.0,
            gpuComputeDemand1080p60: 0.85, bandwidthDemand1080p60GBs: 95.0
        )
        let apexReport = PlayabilityEngine.evaluate(profile: apexProfile, hardware: m4Max64)
        XCTAssertEqual(apexReport.verdict, .unsupported)
        XCTAssertEqual(apexReport.primaryBottleneck, .antiCheat)
        XCTAssertFalse(apexReport.verdict.isInstallRecommended)

        // Loop 1 & 4: Native Metal & M4 Base vs M4 Max scaling
        let games = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        let itTakesTwo = games[0] // 1426210
        let cyberpunk = games[8]  // 1091500
        let ittM4 = PlayabilityEngine.evaluate(game: itTakesTwo, hardware: m4Base16)
        XCTAssertEqual(ittM4.verdict, .runsGreat)
        XCTAssertGreaterThanOrEqual(ittM4.predictedAvgFPS, 58)
        XCTAssertEqual(ittM4.recommendedBackend, "DXMT + MSync")

        // Loop 3: Low storage gate catches insufficient disk before install
        let ittLowDisk = PlayabilityEngine.evaluate(game: itTakesTwo, hardware: lowDiskM4)
        XCTAssertEqual(ittLowDisk.verdict, .lowStorage)
        XCTAssertEqual(ittLowDisk.primaryBottleneck, .storage)

        // Loop 3: 8 GB UMA pressure warns on heavy DX12 Cyberpunk while 64 GB M4 Max runs great
        let cpM1 = PlayabilityEngine.evaluate(game: cyberpunk, hardware: m1Base8)
        let cpMax = PlayabilityEngine.evaluate(game: cyberpunk, hardware: m4Max64)
        XCTAssertLessThan(cpM1.predictedAvgFPS, cpMax.predictedAvgFPS)
        XCTAssertEqual(cpMax.verdict, .runsGreat)
    }

    // MARK: - 24. Background Auto-Update Checker (SemVer, ETag 304, Offline Silence, SHA-256)

    private struct MockUpdateTransport: UpdateHTTPTransport {
        let handler: @Sendable (URL, String?) throws -> UpdateHTTPResponse
        func fetchLatestRelease(url: URL, etag: String?) async throws -> UpdateHTTPResponse {
            try handler(url, etag)
        }
    }

    @MainActor
    func testAutoUpdateCheckerSemVerETagCachingSHA256AndOfflineSilence() async {
        XCTAssertTrue(SteaMetalVersion(parsing: "v0.4.0")! < SteaMetalVersion(parsing: "v0.5.0")!)
        XCTAssertTrue(SteaMetalVersion(parsing: "0.5.0-beta.1")! < SteaMetalVersion(parsing: "0.5.0")!)

        let samplePayload = Data("steametal-release-binary".utf8)
        let validSHA = "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        XCTAssertTrue(AutoUpdateChecker.verifySHA256(data: Data(), expectedHex: validSHA))
        XCTAssertFalse(AutoUpdateChecker.verifySHA256(data: samplePayload, expectedHex: validSHA))

        let releaseJSON = """
        {
          "tag_name": "v0.5.0",
          "name": "SteaMetal 0.5.0",
          "html_url": "https://github.com/anandakrishnone/steametal/releases/tag/v0.5.0",
          "body": "Native Swift engine.\\nSHA256: \(validSHA)"
        }
        """.data(using: .utf8)!

        let checker = AutoUpdateChecker(
            currentVersion: SteaMetalVersion(major: 0, minor: 4, patch: 0),
            transport: MockUpdateTransport { _, etag in
                if etag == "\"etag-v050\"" {
                    return UpdateHTTPResponse(statusCode: 304, etag: "\"etag-v050\"", body: Data())
                }
                return UpdateHTTPResponse(statusCode: 200, etag: "\"etag-v050\"", body: releaseJSON)
            }
        )

        let first = await checker.checkNow(silentIfOffline: true)
        if case .updateAvailable(let info) = first {
            XCTAssertEqual(info.version, SteaMetalVersion(major: 0, minor: 5, patch: 0))
            XCTAssertEqual(info.expectedSHA256, validSHA)
        } else {
            XCTFail("Expected updateAvailable, got \(first)")
        }

        // Second check sends cached If-None-Match ETag and hits 304 Not Modified
        let second = await checker.checkNow(silentIfOffline: true)
        if case .upToDate = second {
            XCTAssertEqual(checker.cachedETag, "\"etag-v050\"")
        } else {
            XCTFail("Expected 304 upToDate, got \(second)")
        }

        // Offline failure stays silent during startup background checks
        let offlineChecker = AutoUpdateChecker(
            transport: MockUpdateTransport { _, _ in throw URLError(.notConnectedToInternet) }
        )
        let off = await offlineChecker.checkNow(silentIfOffline: true)
        if case .offlineSilent = off {
            XCTAssertNotNil(offlineChecker.lastCheckedAt)
        } else {
            XCTFail("Expected offlineSilent, got \(off)")
        }
    }

    // MARK: - 25. Full Controller Navigation Layer, Live Circularity Math & Splash Choreography

    @MainActor
    func testControllerNavigationCircularityMathAndSplashChoreographyPhases() {
        // 36-sector circularity analyzer accuracy on unit circle vs square gate
        var perfect = CircularityAnalyzer()
        for i in 0..<36 {
            let theta = (Double(i) / 36.0) * 2.0 * .pi
            perfect.record(StickAxisVector(x: cos(theta), y: sin(theta)))
        }
        XCTAssertEqual(perfect.coveredSectors, 36)
        XCTAssertLessThan(perfect.averageErrorPercent, 0.05)

        let realistic = CircularityAnalyzer.sampleRealisticTrace()
        XCTAssertEqual(realistic.coveredSectors, 36)
        XCTAssertGreaterThan(realistic.averageErrorPercent, 1.0)
        XCTAssertLessThan(realistic.averageErrorPercent, 12.0)

        // Full Gamepad Navigation controls tabs, carousel, drawer, and tester window
        let hub = ControllerHubModel(initialDevices: ConnectedControllerDevice.samplePreviewDevices())
        let model = AppFlowModel(
            games: GameLibraryCatalog.defaultGames(resolveLocalArt: false),
            initialBeat: .home,
            controllerHub: hub
        )
        XCTAssertEqual(model.activeTab, .library)
        XCTAssertEqual(model.activeGameIndex, 0)

        hub.dispatchNav(.moveRight)
        XCTAssertEqual(model.activeGameIndex, 1)
        hub.dispatchNav(.nextTab)
        XCTAssertEqual(model.activeTab, .performance)
        hub.dispatchNav(.nextTab)
        XCTAssertEqual(model.activeTab, .system)
        hub.dispatchNav(.previousTab)
        hub.dispatchNav(.previousTab)
        XCTAssertEqual(model.activeTab, .library)

        hub.dispatchNav(.controllers)
        XCTAssertTrue(model.isControllersPanelOpen)
        hub.dispatchNav(.confirm)
        XCTAssertTrue(hub.isTesterWindowOpen)
        hub.closeConfigureTester()
        hub.dispatchNav(.back)
        XCTAssertFalse(model.isControllersPanelOpen)

        // Splash choreography: Steam crank appears first (0.28) BEFORE titanium M pillars lock in (0.65 -> 1.0)
        let phase1 = SplashChoreographyFrame.evaluate(progress: 0.28)
        let phase2 = SplashChoreographyFrame.evaluate(progress: 0.56)
        let phase3 = SplashChoreographyFrame.evaluate(progress: 1.0)
        XCTAssertGreaterThan(phase1.crankOpacity, 0.7)
        XCTAssertEqual(phase1.pillarsOpacity, 0.0, accuracy: 1e-6)
        XCTAssertGreaterThan(phase2.pillarsOpacity, 0.5)
        XCTAssertEqual(phase3.leftPillarOffsetX, 0.0, accuracy: 1e-6)
        XCTAssertEqual(phase3.rightPillarOffsetX, 0.0, accuracy: 1e-6)
        XCTAssertEqual(phase3.wordmarkOpacity, 1.0, accuracy: 1e-6)
    }
}
