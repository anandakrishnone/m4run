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
                PopupToastItem(
                    kind: .controller,
                    title: "Xbox Wireless connected",
                    subtitle: "Player 1 · 84% · XInput",
                    actionLabel: "Setup",
                    progress: 0.74
                ),
                PopupToastItem(
                    kind: .sync,
                    title: "Library synced",
                    subtitle: "12 Steam games up to date",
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
