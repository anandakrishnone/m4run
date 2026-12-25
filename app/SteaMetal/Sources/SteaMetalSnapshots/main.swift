import AppKit
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import SteaMetalCore

@MainActor
private struct SnapshotRunner {
    let outputDir: URL
    let canvasSize = CGSize(width: 1180, height: 760)
    let scale: CGFloat = 2.0

    func renderAll() throws {
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

        let runningSample = SetupCurve.evaluate(elapsedMs: 5200) // ~41% Initializing Metal graphics
        let earlySample = SetupCurve.evaluate(elapsedMs: 5600)   // ~44% Initializing Metal graphics
        let particles = ThugalgalSimulation.sampleParticles(seed: 0x57EA_3E7A_1001)

        // 01 & 02: Welcome (Dark & Light)
        try render(
            WelcomeView(onContinue: {}),
            theme: .dark,
            filename: "01_welcome_dark.png"
        )
        try render(
            WelcomeView(onContinue: {}),
            theme: .light,
            filename: "02_welcome_light.png"
        )

        // 03 & 04: Sign In with Steam + parallel setup rail (Dark & Light)
        try render(
            SignInView(
                accountName: .constant(""),
                password: .constant(""),
                isPasswordVisible: false,
                errorMessage: nil,
                shakeProgress: 0,
                setupSample: runningSample,
                railPhase: .progress,
                onTogglePasswordVisibility: {},
                onQRScan: {},
                onSubmit: {}
            ),
            theme: .dark,
            filename: "03_signin_dark.png"
        )
        try render(
            SignInView(
                accountName: .constant(""),
                password: .constant(""),
                isPasswordVisible: false,
                errorMessage: nil,
                shakeProgress: 0,
                setupSample: runningSample,
                railPhase: .progress,
                onTogglePasswordVisibility: {},
                onQRScan: {},
                onSubmit: {}
            ),
            theme: .light,
            filename: "04_signin_light.png"
        )

        // 05: Sign In Wrong Credentials (Locked Spring Shake error state)
        try render(
            SignInView(
                accountName: .constant("player.m4"),
                password: .constant("wrongpass12"),
                isPasswordVisible: false,
                errorMessage: "Incorrect account name or password.",
                shakeProgress: 0.095,
                setupSample: runningSample,
                railPhase: .progress,
                onTogglePasswordVisibility: {},
                onQRScan: {},
                onSubmit: {}
            ),
            theme: .dark,
            filename: "05_signin_error_dark.png"
        )

        // 06: Ring Draw + Thugalgal mid-dissolve (80 monochrome particles lifting off ring + checkmark)
        try render(
            SignInView(
                accountName: .constant(""),
                password: .constant(""),
                isPasswordVisible: false,
                errorMessage: nil,
                shakeProgress: 0,
                setupSample: SetupCurve.evaluate(elapsedMs: SetupCurve.defaultTotalDurationMs),
                railPhase: .thugalgalDissolve(fixedElapsedMs: 220),
                thugalgalParticles: particles,
                dissolveStartTime: nil,
                onTogglePasswordVisibility: {},
                onQRScan: {},
                onSubmit: {}
            ),
            theme: .dark,
            filename: "06_thugalgal_dark.png"
        )

        // 07 & 08: Early Sign-In Progress (Dark & Light)
        try render(
            EarlyProgressView(sample: earlySample),
            theme: .dark,
            filename: "07_early_progress_dark.png"
        )
        try render(
            EarlyProgressView(sample: earlySample),
            theme: .light,
            filename: "08_early_progress_light.png"
        )

        // 09, 10 & 11: Locked Home Center Stage + Deep Cast + Minimal Symmetric Hero Bar (Closed)
        let snapshotGames = GameLibraryCatalog.defaultGames(resolveLocalArt: false)
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "09_home_carousel_deep_cast_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .light,
            filename: "10_home_carousel_deep_cast_light.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(2),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "11_home_carousel_deep_cast_step2_dark.png"
        )

        // 12 & 13: Locked Minimal Symmetric Hero Bar with On-Demand Info Whisper Pill Expanded
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(true)
            ),
            theme: .dark,
            filename: "12_home_hero_info_open_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(8),
                isInfoExpanded: .constant(true)
            ),
            theme: .light,
            filename: "13_home_hero_info_open_light.png"
        )

        // 14 & 15: Locked Open Editorial + Left Back All Games Scrollable Library (Dark & Light)
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                isAllGamesOpen: .constant(true),
                libraryFilter: .constant(.all),
                librarySearchQuery: .constant("")
            ),
            theme: .dark,
            filename: "14_home_all_games_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                isAllGamesOpen: .constant(true),
                libraryFilter: .constant(.all),
                librarySearchQuery: .constant("")
            ),
            theme: .light,
            filename: "15_home_all_games_light.png"
        )

        // 16: Locked Bootstrap Sculpt Controller Icon Circle Active Highlight State (Dark)
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                isAllGamesOpen: .constant(false),
                isControllersPanelOpen: .constant(true)
            ),
            theme: .dark,
            filename: "16_home_controller_active_dark.png"
        )

        // Adaptive Library Count States: 0 Games (Satin Ribbon + Orbit Ring), 1 Game & 2 Games in Dark & Light
        let singleGame = Array(snapshotGames.prefix(1))
        let twoGames = Array(snapshotGames.prefix(2))

        try render(
            HomeStageView(
                games: [],
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "home_0_games_dark.png"
        )
        try render(
            HomeStageView(
                games: [],
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .light,
            filename: "home_0_games_light.png"
        )

        try render(
            HomeStageView(
                games: singleGame,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "home_1_game_dark.png"
        )
        try render(
            HomeStageView(
                games: singleGame,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .light,
            filename: "home_1_game_light.png"
        )

        try render(
            HomeStageView(
                games: twoGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "home_2_games_left_dark.png"
        )
        try render(
            HomeStageView(
                games: twoGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false)
            ),
            theme: .light,
            filename: "home_2_games_left_light.png"
        )

        try render(
            HomeStageView(
                games: twoGames,
                activeGameIndex: .constant(1),
                isInfoExpanded: .constant(false)
            ),
            theme: .dark,
            filename: "home_2_games_right_dark.png"
        )
        try render(
            HomeStageView(
                games: twoGames,
                activeGameIndex: .constant(1),
                isInfoExpanded: .constant(false)
            ),
            theme: .light,
            filename: "home_2_games_right_light.png"
        )

        // Locked Bottom-Right Slide-In Popup System: Steam Navy (#162A45) + 360-Degree Live Ring Timer
        let popupCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.controllerConnected(
                    controller: .xbox,
                    batteryPercent: 84,
                    connection: .bluetooth,
                    progress: 0.74
                ),
                PopupToastItem.librarySynced(
                    event: .library(gameCount: 12),
                    progress: 0.58
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: popupCenter
            ),
            theme: .dark,
            filename: "home_popup_steam_navy_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: popupCenter
            ),
            theme: .light,
            filename: "home_popup_steam_navy_light.png"
        )

        // Card 01 Controller Gallery: Xbox Wireless (BT 84%), DualSense (USB-C Connected), Switch Pro (Low Battery BT 14%)
        let ctrlGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.controllerConnected(
                    controller: .xbox,
                    batteryPercent: 84,
                    connection: .bluetooth,
                    progress: 0.78
                ),
                PopupToastItem.controllerConnected(
                    controller: .dualsense,
                    connection: .usbC,
                    progress: 0.64
                ),
                PopupToastItem.controllerConnected(
                    controller: .switchPro,
                    batteryPercent: 14,
                    connection: .bluetooth,
                    progress: 0.42
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: ctrlGalleryCenter
            ),
            theme: .dark,
            filename: "popup_ctrl_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: ctrlGalleryCenter
            ),
            theme: .light,
            filename: "popup_ctrl_gallery_light.png"
        )

        // 6-Controller MIT Vector Contact Check (all 6 silhouettes inside 38x38 Ring Timer on #162A45)
        try render(
            ControllerVectorContactSheet(),
            theme: .dark,
            filename: "popup_ctrl_vectors_dark.png"
        )

        // Card 02 Progress Gallery: Preparing shaders (68%), Shaders ready (100% + Play), Up to date (100% + Restart)
        let itTakesTwo = snapshotGames[0]
        let hollowKnight = snapshotGames[2]
        let hades2 = snapshotGames[3]

        let progressGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.progressTask(
                    metadata: ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 0.68)
                ),
                PopupToastItem.progressTask(
                    metadata: ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 1.0)
                ),
                PopupToastItem.progressTask(
                    metadata: ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 1.0)
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: progressGalleryCenter
            ),
            theme: .dark,
            filename: "popup_progress_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: progressGalleryCenter
            ),
            theme: .light,
            filename: "popup_progress_gallery_light.png"
        )

        // Card 02 2x3 Studio Contact Sheet (In-Progress vs 100% Complete across Shaders, Install, Update + 3x Ring Strip)
        try render(
            ProgressStatesContactSheet(itTakesTwo: itTakesTwo, hollowKnight: hollowKnight),
            theme: .dark,
            filename: "popup_progress_states_dark.png"
        )

        // Card 03 Game Launch (Coral Stop) Gallery: Starting game (orbiting arc) + Now playing (settled 100% ring)
        let launchGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.gameLaunch(
                    metadata: LaunchToastMetadata(game: itTakesTwo, phase: .starting)
                ),
                PopupToastItem.gameLaunch(
                    metadata: LaunchToastMetadata(game: hades2, phase: .running)
                ),
                PopupToastItem.gameLaunch(
                    metadata: LaunchToastMetadata(game: hollowKnight, phase: .starting)
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: launchGalleryCenter
            ),
            theme: .dark,
            filename: "popup_launch_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: launchGalleryCenter
            ),
            theme: .light,
            filename: "popup_launch_gallery_light.png"
        )

        // Card 04 Library Synced (Steam Crest, No Tick, Quiet X) Gallery: all 3 sync events stacked on Home
        let syncGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.librarySynced(
                    event: .library(gameCount: 12),
                    progress: 0.78
                ),
                PopupToastItem.librarySynced(
                    event: .newGame(title: "Hades II"),
                    progress: 0.62
                ),
                PopupToastItem.librarySynced(
                    event: .cloudSaves(gameTitle: "It Takes Two"),
                    progress: 0.46
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: syncGalleryCenter
            ),
            theme: .dark,
            filename: "popup_sync_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: syncGalleryCenter
            ),
            theme: .light,
            filename: "popup_sync_gallery_light.png"
        )

        // Card 05 Battery Low (Coral Controller + Quiet X) Gallery: Xbox 15%, DualSense 8%, Switch Joy-Con 4% left
        let batteryLowGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.controllerBatteryLow(
                    controller: .xbox,
                    batteryPercent: 15,
                    progress: 0.78
                ),
                PopupToastItem.controllerBatteryLow(
                    controller: .dualsense,
                    batteryPercent: 8,
                    progress: 0.62
                ),
                PopupToastItem.controllerBatteryLow(
                    controller: .joycon,
                    batteryPercent: 4,
                    progress: 0.44
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: batteryLowGalleryCenter
            ),
            theme: .dark,
            filename: "popup_battery_low_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: batteryLowGalleryCenter
            ),
            theme: .light,
            filename: "popup_battery_low_gallery_light.png"
        )

        // Card 06 Steam Offline (Solid Cut + Soft Retry) Gallery: Check your connection & Cloud saves paused
        let offlineGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.steamOffline(
                    reason: .connection,
                    progress: 0.78
                ),
                PopupToastItem.steamOffline(
                    reason: .cloudSavesPaused,
                    progress: 0.56
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: offlineGalleryCenter
            ),
            theme: .dark,
            filename: "popup_offline_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: offlineGalleryCenter
            ),
            theme: .light,
            filename: "popup_offline_gallery_light.png"
        )

        // Card 06 3x Zoomed Ring Cutout Fidelity Check (pure white Solid Cut cloud + coral ring on Steam Navy & Hover Navy)
        try render(
            OfflineVectorContactSheet(),
            theme: .dark,
            filename: "popup_offline_vectors_dark.png"
        )

        // Card 07 Launch Failed (Art Coral Ring + Soft Retry) Gallery: It Takes Two, Hades II, Hollow Knight
        let launchFailedGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.launchFailed(
                    game: itTakesTwo,
                    reason: .couldNotLaunch,
                    progress: 0.78
                ),
                PopupToastItem.launchFailed(
                    game: hades2,
                    reason: .closedUnexpectedly,
                    progress: 0.60
                ),
                PopupToastItem.launchFailed(
                    game: hollowKnight,
                    reason: .couldNotLaunch,
                    progress: 0.44
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: launchFailedGalleryCenter
            ),
            theme: .dark,
            filename: "popup_launch_failed_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: launchFailedGalleryCenter
            ),
            theme: .light,
            filename: "popup_launch_failed_gallery_light.png"
        )

        // Card 08 Sign in Again (Steam Coral + Soft Sign in) Gallery: Session expired & Confirm in Steam app
        let sessionGalleryCenter = PopupToastCenter(
            initialItems: [
                PopupToastItem.sessionExpired(
                    reason: .expired,
                    progress: 0.78
                ),
                PopupToastItem.sessionExpired(
                    reason: .confirmInApp,
                    progress: 0.54
                )
            ],
            autoScheduleTimers: false
        )

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: sessionGalleryCenter
            ),
            theme: .dark,
            filename: "popup_session_gallery_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                toastCenter: sessionGalleryCenter
            ),
            theme: .light,
            filename: "popup_session_gallery_light.png"
        )

        // Master 2x4 Verification Sheet: All 8 Locked Steam Navy Popup Cards Side-by-Side on #0A0B0E
        try render(
            MasterEightPopupSheet(
                itTakesTwo: itTakesTwo,
                hades2: hades2
            ),
            theme: .dark,
            filename: "popup_all_8_master_dark.png"
        )

        // Locked Controllers Side Drawer (372pt) + Locked Navy Bridge Bluetooth CTA (Dark & Light)
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                isAllGamesOpen: .constant(false),
                isControllersPanelOpen: .constant(true)
            ),
            theme: .dark,
            filename: "home_drawer_empty_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isInfoExpanded: .constant(false),
                isAllGamesOpen: .constant(false),
                isControllersPanelOpen: .constant(true)
            ),
            theme: .light,
            filename: "home_drawer_empty_light.png"
        )

        // Connected Controllers Side Drawer (Minimal List + Configure CTA) (Dark & Light)
        let sampleControllers = ConnectedControllerDevice.samplePreviewDevices()
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isControllersPanelOpen: .constant(true),
                connectedDevices: sampleControllers,
                showControllerNavHint: true,
                controllerPromptStyle: .xbox
            ),
            theme: .dark,
            filename: "home_drawer_connected_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                isControllersPanelOpen: .constant(true),
                connectedDevices: sampleControllers,
                showControllerNavHint: true,
                controllerPromptStyle: .xbox
            ),
            theme: .light,
            filename: "home_drawer_connected_light.png"
        )

        // Live Gamepad Hardware Tester & Configure Window (Dark & Light)
        let activeDiag = LiveGamepadDiagnosticState.sampleActiveState()
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                connectedDevices: sampleControllers,
                testerDevice: sampleControllers[0],
                gamepadDiagnostics: activeDiag
            ),
            theme: .dark,
            filename: "controller_tester_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                connectedDevices: sampleControllers,
                testerDevice: sampleControllers[0],
                gamepadDiagnostics: activeDiag
            ),
            theme: .light,
            filename: "controller_tester_light.png"
        )

        // Choreographed Splash Screen Storyboard (Steam Crank -> Titanium M -> SteaMetal)
        try render(
            SplashChoreographySheet(),
            theme: .dark,
            filename: "splash_steam_then_m_dark.png"
        )

        // Pre-Install Playability & Spec Readiness Sheet (Dark & Light)
        let m4Spec = MacHardwareSpec.presetM4Base16GB(availableStorageGB: 148)
        let cpGame = snapshotGames[8] // Cyberpunk 2077 (Cloud)
        let cpReport = PlayabilityEngine.evaluate(game: cpGame, hardware: m4Spec)
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(8),
                hardwareSpec: m4Spec,
                playabilitySheetGame: cpGame,
                playabilitySheetReport: cpReport
            ),
            theme: .dark,
            filename: "playability_report_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(8),
                hardwareSpec: m4Spec,
                playabilitySheetGame: cpGame,
                playabilitySheetReport: cpReport
            ),
            theme: .light,
            filename: "playability_report_light.png"
        )

        // Performance Tab: Live FPS & Frametime Sparkline, Current Usage, Background Activity & Logs
        let perfProfiler = FrametimeRingProfiler()
        for i in 0..<120 {
            let ms = (i == 42 || i == 96) ? 21.4 : (16.4 + Double((i * 19) % 9) * 0.08)
            perfProfiler.record(frametimeMs: ms, width: 1920, height: 1080)
        }
        let perfLogs = SteaMetalLogStore()
        perfLogs.seedInitialRuntimeEntries(chipName: m4Spec.chipName, memoryGB: m4Spec.unifiedMemoryGB)
        perfLogs.append(level: .notice, category: .playability, message: "Verified It Takes Two: Runs Great (60 FPS, DXMT + MSync).")
        perfLogs.append(level: .info, category: .metal, message: "DXMT shader cache warmed (142 pipelines, 0 compilation hitches).")

        let sampleTelemetry = SystemTelemetrySnapshot(
            timestamp: Date(),
            cpuPercent: 24.0,
            gpuPercent: 68.0,
            gpuRendererPercent: 64.0,
            gpuTilerPercent: 28.0,
            gpuInUseMemoryMB: 2140.0,
            metalAllocatedMB: 410.0,
            metalWorkingSetMaxGB: 10.7,
            memoryUsedGB: 9.4,
            memoryTotalGB: 16.0,
            memoryCompressedGB: 1.2,
            appMemoryMB: 62.0,
            wineProcessCount: 2,
            wineMemoryMB: 1840.0,
            thermal: .nominal,
            isLowPowerMode: false
        )
        let sampleBgTasks = [
            BackgroundTaskUsage(id: "core", name: "SteaMetal Native Core", detail: "Metal UI, telemetry & launcher", stateLabel: "Active", cpuPercent: 1.4, memoryMB: 62, isActive: true),
            BackgroundTaskUsage(id: "pad", name: "GameController Hub", detail: "2 controllers active (250 Hz)", stateLabel: "Connected", cpuPercent: 0.2, memoryMB: 6.4, isActive: true),
            BackgroundTaskUsage(id: "upd", name: "Background Update Check", detail: "Up to date (v0.4.0)", stateLabel: "Standby", cpuPercent: 0.0, memoryMB: 2.1, isActive: false),
            BackgroundTaskUsage(id: "dxmt", name: "DXMT Shader Cache", detail: "Persistent Metal archive ready", stateLabel: "Ready", cpuPercent: 0.0, memoryMB: 18, isActive: false)
        ]

        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                activeTab: .constant(.performance),
                hardwareSpec: m4Spec,
                telemetrySnapshot: sampleTelemetry,
                frametimesMs: perfProfiler.recentFrametimesMs(maxPoints: 90),
                frametimeMetrics: perfProfiler.computeMetrics(),
                backgroundTasks: sampleBgTasks,
                logStore: perfLogs
            ),
            theme: .dark,
            filename: "performance_logs_dark.png"
        )
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                activeTab: .constant(.performance),
                hardwareSpec: m4Spec,
                telemetrySnapshot: sampleTelemetry,
                frametimesMs: perfProfiler.recentFrametimesMs(maxPoints: 90),
                frametimeMetrics: perfProfiler.computeMetrics(),
                backgroundTasks: sampleBgTasks,
                logStore: perfLogs
            ),
            theme: .light,
            filename: "performance_logs_light.png"
        )

        // System Tab: Hardware Spec + Background Auto-Updater + GPU Guard
        let sysUpdater = AutoUpdateChecker(currentVersion: SteaMetalVersion(major: 0, minor: 4, patch: 0))
        sysUpdater.status = .upToDate(current: SteaMetalVersion(major: 0, minor: 4, patch: 0), checkedAt: Date())
        try render(
            HomeStageView(
                games: snapshotGames,
                activeGameIndex: .constant(0),
                activeTab: .constant(.system),
                hardwareSpec: m4Spec,
                updateChecker: sysUpdater
            ),
            theme: .dark,
            filename: "system_updater_dark.png"
        )
    }

    private func render<V: View>(_ view: V, theme: SteaMetalTheme, filename: String) throws {
        let wrapped = view
            .frame(width: canvasSize.width, height: canvasSize.height)
            .environment(\.steametalTheme, theme)
            .environment(\.steametalSnapshotMode, true)
            .environment(\.colorScheme, theme.isDark ? .dark : .light)

        let renderer = ImageRenderer(content: wrapped)
        renderer.proposedSize = ProposedViewSize(canvasSize)
        renderer.scale = scale

        guard let cgImage = renderer.cgImage else {
            throw NSError(
                domain: "SteaMetalSnapshots",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Failed to rasterize \(filename)"]
            )
        }

        let targetURL = outputDir.appendingPathComponent(filename)
        guard let dest = CGImageDestinationCreateWithURL(
            targetURL as CFURL,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw NSError(
                domain: "SteaMetalSnapshots",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "Failed to open PNG destination \(targetURL.path)"]
            )
        }

        CGImageDestinationAddImage(dest, cgImage, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw NSError(
                domain: "SteaMetalSnapshots",
                code: 3,
                userInfo: [NSLocalizedDescriptionKey: "Failed to finalize PNG \(targetURL.path)"]
            )
        }

        print("[ok] \(filename) (\(cgImage.width)x\(cgImage.height))")
    }
}

private struct ControllerVectorContactSheet: View {
    @Environment(\.steametalTheme) private var theme

    private let specs: [(HardwareControllerKind, Int?, ControllerConnectionType, Double)] = [
        (.xbox, 84, .bluetooth, 0.78),
        (.dualsense, nil, .usbC, 0.70),
        (.ds4, 78, .bluetooth, 0.62),
        (.switchPro, 14, .bluetooth, 0.44),
        (.joycon, 64, .bluetooth, 0.82),
        (.generic, nil, .usbC, 0.90)
    ]

    var body: some View {
        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(spacing: 34) {
                VStack(spacing: 6) {
                    Text("Card 01 · 6 MIT Hardware Controller Vectors")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(theme.primaryInk)
                    Text("Exact 1:1 Steam Navy (#162A45) 38x38 Ring Timer + 3x Cutout Fidelity Check")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.mutedInk)
                }

                // 2x3 Grid of exact 1:1 Steam Navy Card 01 popups
                VStack(spacing: 16) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 18) {
                            ForEach(0..<2, id: \.self) { col in
                                let entry = specs[row * 2 + col]
                                let item = PopupToastItem.controllerConnected(
                                    controller: entry.0,
                                    batteryPercent: entry.1,
                                    connection: entry.2,
                                    progress: entry.3
                                )
                                SteamNavyPopupCardView(item: item)
                            }
                        }
                    }
                }

                // Magnified 3x silhouette inspection strip on Steam Navy (#162A45)
                HStack(spacing: 16) {
                    ForEach(specs, id: \.0.id) { entry in
                        let kind = entry.0
                        let ringSize = kind.ringIconSize(baseWidth: 23.0)
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .stroke(SteamNavyPopupSpec.ringTrackStroke, lineWidth: 2.5)
                                    .frame(width: 96, height: 96)
                                Circle()
                                    .trim(from: 0, to: CGFloat(entry.3))
                                    .stroke(
                                        (entry.1 ?? 100) < 20 && entry.2 == .bluetooth
                                            ? SteamNavyPopupSpec.warningAccent
                                            : Color.white,
                                        style: StrokeStyle(lineWidth: 2.5, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 96, height: 96)

                                HardwareControllerIconView(
                                    kind: kind,
                                    size: CGSize(width: ringSize.width * 2.8, height: ringSize.height * 2.8)
                                )
                                .foregroundStyle(Color.white)
                            }
                            .frame(width: 112, height: 112)
                            .background(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(SteamNavyPopupSpec.surfaceFill)
                            )

                            Text(kind.displayName)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.mutedInk)
                        }
                    }
                }
            }
            .padding(44)
        }
    }
}

private struct ProgressStatesContactSheet: View {
    @Environment(\.steametalTheme) private var theme

    let itTakesTwo: GameLibraryItem
    let hollowKnight: GameLibraryItem

    private var entries: [(String, ProgressToastMetadata)] {
        [
            ("Shaders 68%", ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 0.68)),
            ("Shaders 100%", ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 1.0)),
            ("Install 42%", ProgressToastMetadata(task: .install, game: hollowKnight, progress: 0.42)),
            ("Install 100%", ProgressToastMetadata(task: .install, game: hollowKnight, progress: 1.0)),
            ("Update 74%", ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 0.74)),
            ("Update 100%", ProgressToastMetadata(task: .update, subject: "Version 1.2", progress: 1.0))
        ]
    }

    var body: some View {
        let rows = entries
        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(spacing: 34) {
                VStack(spacing: 6) {
                    Text("Card 02 · Progress & Shaders Artwork Ring")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(theme.primaryInk)
                    Text("In-Progress vs 100% Complete Across Shaders, Install, and Update + 3x Ring Check")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.mutedInk)
                }

                // 2x3 Grid: Left = In Progress, Right = 100% Complete with Play / Restart CTA
                VStack(spacing: 16) {
                    ForEach(0..<3, id: \.self) { row in
                        HStack(spacing: 18) {
                            ForEach(0..<2, id: \.self) { col in
                                let meta = rows[row * 2 + col].1
                                SteamNavyPopupCardView(item: PopupToastItem.progressTask(metadata: meta))
                            }
                        }
                    }
                }

                // Magnified 3x Artwork Ring fidelity inspection strip on Steam Navy (#162A45)
                HStack(spacing: 16) {
                    ForEach(0..<rows.count, id: \.self) { idx in
                        let label = rows[idx].0
                        let meta = rows[idx].1
                        VStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .stroke(SteamNavyPopupSpec.ringTrackStroke, lineWidth: 5.0)
                                    .frame(width: 96, height: 96)

                                Circle()
                                    .trim(from: 0, to: CGFloat(meta.progress))
                                    .stroke(
                                        Color.white,
                                        style: StrokeStyle(lineWidth: 5.0, lineCap: .round)
                                    )
                                    .rotationEffect(.degrees(-90))
                                    .frame(width: 96, height: 96)

                                if let cover = meta.gameCover, meta.usesGameArtwork {
                                    ZStack {
                                        Circle()
                                            .fill(SteamNavyPopupSpec.progressArtBackdrop)
                                        GameCoverArtView(cover: cover)
                                            .opacity(
                                                meta.isComplete
                                                    ? SteamNavyPopupSpec.progressArtCompleteOpacity
                                                    : SteamNavyPopupSpec.progressArtActiveOpacity
                                            )
                                        if meta.isComplete {
                                            MagnifiedCheckGlyph()
                                                .stroke(
                                                    Color.white,
                                                    style: StrokeStyle(lineWidth: 6.2, lineCap: .round, lineJoin: .round)
                                                )
                                                .frame(width: 46, height: 46)
                                        }
                                    }
                                    .frame(width: 76, height: 76)
                                    .clipShape(Circle())
                                } else if meta.isComplete {
                                    MagnifiedCheckGlyph()
                                        .stroke(
                                            Color.white,
                                            style: StrokeStyle(lineWidth: 6.2, lineCap: .round, lineJoin: .round)
                                        )
                                        .frame(width: 46, height: 46)
                                } else {
                                    BrandIconView(size: 70)
                                }
                            }
                            .frame(width: 112, height: 112)
                            .background(
                                RoundedRectangle(cornerRadius: 22, style: .continuous)
                                    .fill(SteamNavyPopupSpec.surfaceFill)
                            )

                            Text(label)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(theme.mutedInk)
                        }
                    }
                }
            }
            .padding(44)
        }
    }
}

private struct MagnifiedCheckGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 5.5 * sx, y: 12.5 * sy))
        path.addLine(to: CGPoint(x: 10.0 * sx, y: 17.0 * sy))
        path.addLine(to: CGPoint(x: 18.8 * sx, y: 7.8 * sy))
        return path
    }
}

private struct OfflineVectorContactSheet: View {
    @Environment(\.steametalTheme) private var theme

    var body: some View {
        ZStack {
            theme.canvasBackground
                .ignoresSafeArea()

            VStack(spacing: 40) {
                VStack(spacing: 6) {
                    Text("Card 06 · Steam Offline Solid Cut Cloud")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(theme.primaryInk)
                    Text("Pure White Sculpted Cloud + Transparent Knockout Moat + Coral Ring + Soft Retry")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(theme.mutedInk)
                }

                HStack(spacing: 20) {
                    SteamNavyPopupCardView(
                        item: PopupToastItem.steamOffline(reason: .connection, progress: 0.78)
                    )
                    SteamNavyPopupCardView(
                        item: PopupToastItem.steamOffline(reason: .cloudSavesPaused, progress: 0.56)
                    )
                }

                // 3x Magnified Knockout Fidelity Check across base Steam Navy (#162A45) and hover Navy (#1A3150)
                HStack(spacing: 32) {
                    magnifiedRingTile(
                        label: "3x Base Steam Navy (#162A45)",
                        fillColor: SteamNavyPopupSpec.surfaceFill,
                        fraction: 0.78
                    )
                    magnifiedRingTile(
                        label: "3x Hover Steam Navy (#1A3150)",
                        fillColor: Color(hex: 0x1A3150),
                        fraction: 0.56
                    )
                }
            }
            .padding(48)
        }
    }

    private func magnifiedRingTile(label: String, fillColor: Color, fraction: Double) -> some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .stroke(SteamNavyPopupSpec.ringTrackStroke, lineWidth: 5.25)
                    .frame(width: 99, height: 99)

                Circle()
                    .trim(from: 0, to: CGFloat(fraction))
                    .stroke(
                        SteamNavyPopupSpec.warningAccent,
                        style: StrokeStyle(lineWidth: 5.25, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 99, height: 99)

                SolidCutCloudIconView(size: 64.5)
            }
            .frame(width: 140, height: 140)
            .background(
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .fill(fillColor)
            )

            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(theme.mutedInk)
        }
    }
}

private struct MasterEightPopupSheet: View {
    let itTakesTwo: GameLibraryItem
    let hades2: GameLibraryItem

    private var cards: [(String, PopupToastItem)] {
        [
            (
                "01 · Controller Connected (Beside Title + Solid Setup)",
                PopupToastItem.controllerConnected(
                    controller: .xbox,
                    batteryPercent: 84,
                    connection: .bluetooth,
                    progress: 0.78
                )
            ),
            (
                "02 · Progress & Shaders (Artwork Ring + Solid Play)",
                PopupToastItem.progressTask(
                    metadata: ProgressToastMetadata(task: .shaders, game: itTakesTwo, progress: 1.0)
                )
            ),
            (
                "03 · Game Launch (Artwork Sweep + Coral Stop)",
                PopupToastItem.gameLaunch(
                    metadata: LaunchToastMetadata(game: itTakesTwo, phase: .starting)
                )
            ),
            (
                "04 · Library Synced (Steam Crest + Quiet X)",
                PopupToastItem.librarySynced(
                    event: .library(gameCount: 12),
                    progress: 0.72
                )
            ),
            (
                "05 · Battery Low (Coral Controller + Quiet X)",
                PopupToastItem.controllerBatteryLow(
                    controller: .xbox,
                    batteryPercent: 15,
                    progress: 0.76
                )
            ),
            (
                "06 · Steam Offline (Solid Cut Cloud + Soft Retry)",
                PopupToastItem.steamOffline(
                    reason: .connection,
                    progress: 0.78
                )
            ),
            (
                "07 · Launch Failed (Art Coral Ring + Soft Retry)",
                PopupToastItem.launchFailed(
                    game: hades2,
                    reason: .closedUnexpectedly,
                    progress: 0.64
                )
            ),
            (
                "08 · Sign in Again (Steam Coral + Soft Sign in)",
                PopupToastItem.sessionExpired(
                    reason: .expired,
                    progress: 0.74
                )
            )
        ]
    }

    var body: some View {
        let entries = cards
        ZStack {
            Color(hex: 0x0A0B0E)
                .ignoresSafeArea()

            VStack(spacing: 30) {
                VStack(spacing: 6) {
                    Text("SteaMetal · Complete Locked 8-Card Popup Suite")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(Color.white)
                    Text("Pure Flat 2D Steam Navy (#162A45) · 334pt x 22pt Radius · 38x38 Ring System")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.56))
                }

                VStack(spacing: 22) {
                    ForEach(0..<4, id: \.self) { row in
                        HStack(spacing: 28) {
                            ForEach(0..<2, id: \.self) { col in
                                let entry = entries[row * 2 + col]
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(entry.0)
                                        .font(.system(size: 11.5, weight: .medium))
                                        .foregroundStyle(Color.white.opacity(0.54))
                                        .padding(.leading, 4)

                                    SteamNavyPopupCardView(item: entry.1)
                                }
                            }
                        }
                    }
                }
            }
            .padding(44)
        }
    }
}

private struct SplashChoreographySheet: View {
    var body: some View {
        ZStack {
            Color(hex: 0x0A0B0E).ignoresSafeArea()
            VStack(spacing: 34) {
                VStack(spacing: 6) {
                    Text("SteaMetal · Splash Screen Choreography")
                        .font(.system(size: 24, weight: .semibold))
                        .tracking(-0.6)
                        .foregroundStyle(.white)
                    Text("Phase 1: Steam Crank Emerges  ·  Phase 2: Machined Titanium M Locks In  ·  Phase 3: SteaMetal")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.56))
                }
                HStack(spacing: 56) {
                    beatCard("Beat 01 · 32% (Steam Appears)", progress: 0.32)
                    beatCard("Beat 02 · 58% (M Glides In)", progress: 0.58)
                    beatCard("Beat 03 · 100% (Locked Mark)", progress: 1.0)
                }
            }
            .padding(44)
        }
    }

    private func beatCard(_ label: String, progress: Double) -> some View {
        let frame = SplashChoreographyFrame.evaluate(progress: progress)
        return VStack(spacing: 18) {
            VStack(spacing: 18) {
                ChoreographedBrandEmblemCanvas(frame: frame, size: 112)
                    .frame(width: 112, height: 112)
                Text("SteaMetal")
                    .font(.system(size: 20, weight: .semibold))
                    .tracking(-0.6)
                    .foregroundStyle(.white)
                    .opacity(frame.wordmarkOpacity)
                    .offset(y: frame.wordmarkOffsetY)
            }
            .frame(width: 240, height: 220)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color(hex: 0x13151B))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 1)
                    )
            )
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.62))
        }
    }
}

private func parseOutputDirectory(from arguments: [String]) -> URL {
    if let flagIndex = arguments.firstIndex(of: "--out"), flagIndex + 1 < arguments.count {
        return URL(fileURLWithPath: arguments[flagIndex + 1], isDirectory: true)
    }
    if let envOut = ProcessInfo.processInfo.environment["STEAMETAL_SNAPSHOT_OUT"], !envOut.isEmpty {
        return URL(fileURLWithPath: envOut, isDirectory: true)
    }
    return URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
        .appendingPathComponent("snapshots", isDirectory: true)
}

@main
struct SteaMetalSnapshotsMain {
    static func main() {
        MainActor.assumeIsolated {
            let app = NSApplication.shared
            app.setActivationPolicy(.prohibited)

            let outDir = parseOutputDirectory(from: CommandLine.arguments)
            let runner = SnapshotRunner(outputDir: outDir)
            do {
                try runner.renderAll()
            } catch {
                fputs("Snapshot error: \(error.localizedDescription)\n", stderr)
                exit(1)
            }
        }
    }
}
