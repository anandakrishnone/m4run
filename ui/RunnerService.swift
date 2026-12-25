import Foundation
import GameController
import SwiftUI

@MainActor
final class RunnerService: ObservableObject {
    @Published var status: SystemStatus = .empty
    @Published var gpuHistory: [Double] = Array(repeating: 0, count: 28)
    @Published var profiles: [GameProfileInfo] = []
    @Published var selectedAppId: String? = "1426210"
    @Published var benchmarks: [BenchmarkRow] = []
    @Published var launchOptions: LaunchOptions = LaunchOptions()

    @Published var isRunningGame: Bool = false
    @Published var isSteamLaunching: Bool = false
    @Published var consoleLog: String = ""
    @Published var statusBanner: String? = nil

    // Live native GameController state
    @Published var connectedControllers: [String] = []
    @Published var stickX: Double = 0
    @Published var stickY: Double = 0
    @Published var lastControllerButton: String = "Idle"

    private var activeProcess: Process?
    private var pollTimer: Timer?
    private var controllerObservers: [NSObjectProtocol] = []

    var m4runBinary: String {
        let candidates = [
            NSString(string: "~/.local/bin/m4run").expandingTildeInPath,
            "/usr/local/bin/m4run",
            "/opt/homebrew/bin/m4run",
            Bundle.main.bundlePath + "/Contents/MacOS/m4run-cli"
        ]
        for path in candidates where FileManager.default.isExecutableFile(atPath: path) {
            return path
        }
        return "m4run"
    }

    init() {
        setupControllerMonitoring()
        refreshAll()
        startPolling()
    }

    func startPolling() {
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.refreshStatus()
            }
        }
    }

    func refreshAll() {
        refreshStatus()
        refreshProfiles()
    }

    func refreshStatus() {
        let bin = m4runBinary
        Task.detached(priority: .utility) {
            guard let data = Self.runSyncCapture(bin, args: ["status", "--json"]),
                  let parsed = try? JSONDecoder().decode(SystemStatus.self, from: data) else {
                return
            }
            await MainActor.run {
                self.status = parsed
                self.gpuHistory.append(parsed.gpu_util_pct)
                if self.gpuHistory.count > 28 {
                    self.gpuHistory.removeFirst(self.gpuHistory.count - 28)
                }
            }
        }
    }

    func refreshProfiles() {
        let bin = m4runBinary
        Task.detached(priority: .userInitiated) {
            guard let data = Self.runSyncCapture(bin, args: ["profiles", "--json"]),
                  let parsed = try? JSONDecoder().decode([GameProfileInfo].self, from: data) else {
                return
            }
            await MainActor.run {
                self.profiles = parsed
                if self.selectedAppId == nil || !parsed.contains(where: { $0.appid == self.selectedAppId }) {
                    self.selectedAppId = parsed.first?.appid
                }
                if let current = self.selectedProfile {
                    self.applyDefaults(from: current)
                    self.refreshBenchmarks(for: current.appid)
                }
            }
        }
    }

    var selectedProfile: GameProfileInfo? {
        profiles.first(where: { $0.appid == selectedAppId })
    }

    func selectGame(_ appid: String) {
        selectedAppId = appid
        if let p = selectedProfile {
            applyDefaults(from: p)
            refreshBenchmarks(for: appid)
        }
    }

    func applyDefaults(from p: GameProfileInfo) {
        let mode = EngineMode(rawValue: p.preferred_backend) ?? .dxmt
        launchOptions.mode = mode
        launchOptions.resolution = p.internal_res
        launchOptions.paceFps = p.target_fps
        launchOptions.metalfxScale = p.metalfx_scale
        launchOptions.forceDx12 = (mode == .metal4 && p.graphics_api.uppercased() == "DX12")
    }

    func refreshBenchmarks(for appid: String) {
        let bin = m4runBinary
        Task.detached(priority: .userInitiated) {
            guard let data = Self.runSyncCapture(bin, args: ["compare", appid, "--json"]),
                  let parsed = try? JSONDecoder().decode([BenchmarkRow].self, from: data) else {
                await MainActor.run { self.benchmarks = [] }
                return
            }
            await MainActor.run {
                self.benchmarks = parsed.reversed()
            }
        }
    }

    func launchSelectedGame() {
        guard let p = selectedProfile, !isRunningGame else { return }

        var args = ["run", p.appid, "--mode", launchOptions.mode.rawValue, "--direct"]
        if launchOptions.gpuGuard { args.append("--gpu-guard") }
        if launchOptions.keepSteam { args.append("--keep-steam") }
        if !launchOptions.metalHud { args.append("--no-hud") }
        if launchOptions.lowFx { args.append("--low-fx") }
        if launchOptions.forceDx12 && launchOptions.mode == .metal4 {
            args.append("--dx12")
        }
        if launchOptions.resolution != "Native" {
            args.append(contentsOf: ["--res", launchOptions.resolution])
        }
        if launchOptions.paceFps == 0 {
            args.append("--uncap")
        } else {
            args.append(contentsOf: ["--uncap", "--pace", "\(launchOptions.paceFps)"])
        }
        if launchOptions.mode == .dxmt && launchOptions.metalfxScale > 1.01 {
            args.append(contentsOf: ["--metalfx", String(format: "%.2f", launchOptions.metalfxScale)])
        }

        let noteStr = launchOptions.notes.isEmpty
            ? "\(launchOptions.mode.title) | \(launchOptions.resolution) | \(launchOptions.paceFps == 0 ? "Uncapped" : "\(launchOptions.paceFps) FPS")"
            : launchOptions.notes
        args.append(contentsOf: ["--notes", noteStr])

        consoleLog = "Launching \(p.name) via m4run \(args.joined(separator: " "))\n\n"
        statusBanner = "Running \(p.name) (\(launchOptions.mode.title))..."
        isRunningGame = true

        runStreaming(args: args) { [weak self] code in
            guard let self else { return }
            self.isRunningGame = false
            self.statusBanner = code == 0
                ? "Finished \(p.name) cleanly. Benchmark updated."
                : "\(p.name) exited with code \(code)."
            self.refreshBenchmarks(for: p.appid)
            self.refreshStatus()
        }
    }

    func stopRunningGame() {
        activeProcess?.terminate()
        activeProcess = nil
        isRunningGame = false
        statusBanner = "Stopped active launch."
    }

    func launchWindowsSteam() {
        guard !isSteamLaunching else { return }
        isSteamLaunching = true
        statusBanner = "Starting Wine 10 + MSync Windows Steam..."
        appendLog("\n==> Starting Windows Steam (Wine 10 + Mach MSync)...\n")

        let bin = m4runBinary
        Task.detached {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: bin)
            proc.arguments = ["steam", "--mode", "dxmt"]
            let pipe = Pipe()
            proc.standardOutput = pipe
            proc.standardError = pipe
            try? proc.run()
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await MainActor.run {
                self.isSteamLaunching = false
                self.statusBanner = "Windows Steam started in Wine 10 + MSync."
                self.refreshStatus()
            }
        }
    }

    func previewGpuGuard() {
        let bin = m4runBinary
        Task.detached {
            if let data = Self.runSyncCapture(bin, args: ["gpu-guard", "--dry-run"]),
               let out = String(data: data, encoding: .utf8) {
                await MainActor.run {
                    self.appendLog("\n\(out)\n")
                    self.statusBanner = "GPU Guard dry-run complete (see console)."
                }
            }
        }
    }

    func resumePausedApps() {
        let bin = m4runBinary
        Task.detached {
            if let data = Self.runSyncCapture(bin, args: ["resume"]),
               let out = String(data: data, encoding: .utf8) {
                await MainActor.run {
                    self.appendLog("\n\(out)\n")
                    self.statusBanner = out.trimmingCharacters(in: .whitespacesAndNewlines)
                    self.refreshStatus()
                }
            }
        }
    }

    func killAllWine() {
        let bin = m4runBinary
        Task.detached {
            let _ = Self.runSyncCapture(bin, args: ["kill"])
            await MainActor.run {
                self.isRunningGame = false
                self.statusBanner = "Stopped all Wine and Steam processes."
                self.refreshStatus()
            }
        }
    }

    func addNewGameProfile(appid: String, name: String, engine: String, backend: EngineMode) {
        let bin = m4runBinary
        Task.detached {
            let args = [
                "profile", "init", appid.trimmingCharacters(in: .whitespaces),
                "--name", name.trimmingCharacters(in: .whitespaces),
                "--engine", engine,
                "--backend", backend.rawValue
            ]
            let outData = Self.runSyncCapture(bin, args: args) ?? Data()
            let outStr = String(data: outData, encoding: .utf8) ?? ""
            await MainActor.run {
                self.appendLog("\n\(outStr)\n")
                self.statusBanner = "Created profile for AppID \(appid)."
                self.refreshProfiles()
                self.selectedAppId = appid
            }
        }
    }

    private func appendLog(_ text: String) {
        consoleLog.append(text)
        if consoleLog.count > 24000 {
            consoleLog = String(consoleLog.suffix(20000))
        }
    }

    private func runStreaming(args: [String], onFinish: @escaping @MainActor (Int32) -> Void) {
        let bin = m4runBinary
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: bin)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        activeProcess = proc

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { return }
            if let chunk = String(data: data, encoding: .utf8) {
                Task { @MainActor in
                    self?.appendLog(chunk)
                }
            }
        }

        proc.terminationHandler = { [weak self] finished in
            pipe.fileHandleForReading.readabilityHandler = nil
            let remaining = pipe.fileHandleForReading.readDataToEndOfFile()
            let tail = String(data: remaining, encoding: .utf8) ?? ""
            let code = finished.terminationStatus
            Task { @MainActor in
                if !tail.isEmpty {
                    self?.appendLog(tail)
                }
                self?.activeProcess = nil
                onFinish(code)
            }
        }

        do {
            try proc.run()
        } catch {
            appendLog("[ERROR] Failed to launch \(bin): \(error.localizedDescription)\n")
            isRunningGame = false
            statusBanner = "Launch failed: \(error.localizedDescription)"
        }
    }

    private nonisolated static func runSyncCapture(_ executable: String, args: [String]) -> Data? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return data
        } catch {
            return nil
        }
    }

    // MARK: - Native Apple GameController.framework Live Tester

    private func setupControllerMonitoring() {
        GCController.shouldMonitorBackgroundEvents = true
        refreshControllers()

        let nc = NotificationCenter.default
        let c1 = nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        let c2 = nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshControllers() }
        }
        controllerObservers = [c1, c2]
    }

    func refreshControllers() {
        let ctrls = GCController.controllers()
        connectedControllers = ctrls.map { $0.vendorName ?? "Game Controller" }

        for ctrl in ctrls {
            guard let gp = ctrl.extendedGamepad else { continue }
            gp.leftThumbstick.valueChangedHandler = { [weak self] _, x, y in
                Task { @MainActor in
                    self?.stickX = Double(x)
                    self?.stickY = Double(y)
                }
            }
            gp.buttonA.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "A" } }
            }
            gp.buttonB.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "B" } }
            }
            gp.buttonX.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "X" } }
            }
            gp.buttonY.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "Y" } }
            }
            gp.leftShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "LB" } }
            }
            gp.rightShoulder.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "RB" } }
            }
            gp.buttonMenu.pressedChangedHandler = { [weak self] _, _, pressed in
                if pressed { Task { @MainActor in self?.lastControllerButton = "Menu" } }
            }
        }
    }
}
