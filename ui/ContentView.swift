import SwiftUI

struct ContentView: View {
    @ObservedObject var runner: RunnerService
    @State private var showAddGameSheet = false
    @State private var showConsole = false

    var body: some View {
        NavigationSplitView {
            sidebarView
                .navigationSplitViewColumnWidth(min: 235, ideal: 255, max: 290)
        } detail: {
            if let profile = runner.selectedProfile {
                detailView(for: profile)
            } else {
                emptyDetailView
            }
        }
        .sheet(isPresented: $showAddGameSheet) {
            AddGameSheet(runner: runner, isPresented: $showAddGameSheet)
        }
        .frame(minWidth: 980, minHeight: 680)
    }

    // MARK: - Sidebar

    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Brand Header
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(Color.primary.opacity(0.08))
                        .frame(width: 34, height: 34)
                    Image(systemName: "cpu")
                        .font(.system(size: 16, weight: .semibold))
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("m4run")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Apple Silicon · Metal 4")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 14)
            .padding(.bottom, 12)

            // Live M4 Telemetry Card
            m4TelemetryCard
                .padding(.horizontal, 12)
                .padding(.bottom, 14)

            // Library Section Header
            HStack {
                Text("STEAM LIBRARY")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    showAddGameSheet = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.borderless)
                .help("Add Steam Game Profile")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 6)

            // Game List
            List(selection: Binding(
                get: { runner.selectedAppId },
                set: { if let id = $0 { runner.selectGame(id) } }
            )) {
                ForEach(runner.profiles) { game in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(game.installed ? Color.green : Color.secondary.opacity(0.35))
                            .frame(width: 7, height: 7)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(game.name)
                                .font(.system(size: 13, weight: .medium))
                                .lineLimit(1)
                            Text("\(game.engine) · \(game.target_fps) FPS")
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .padding(.vertical, 3)
                    .tag(game.appid)
                }
            }
            .listStyle(.sidebar)

            Divider()

            // Quick Runtime Actions
            VStack(spacing: 7) {
                HStack(spacing: 7) {
                    Button {
                        runner.launchWindowsSteam()
                    } label: {
                        Label(
                            runner.status.wine_active ? "Steam Live" : "Start Steam",
                            systemImage: "gamecontroller.fill"
                        )
                        .font(.system(size: 11.5, weight: .medium))
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        runner.previewGpuGuard()
                        showConsole = true
                    } label: {
                        Label("GPU Guard", systemImage: "shield.lefthalf.filled")
                            .font(.system(size: 11.5, weight: .medium))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }

                HStack(spacing: 7) {
                    Button {
                        runner.resumePausedApps()
                    } label: {
                        Label("Resume Apps", systemImage: "play.circle")
                            .font(.system(size: 11, weight: .regular))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button(role: .destructive) {
                        runner.killAllWine()
                    } label: {
                        Label("Stop Wine", systemImage: "xmark.circle")
                            .font(.system(size: 11, weight: .regular))
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
            }
            .padding(12)
        }
    }

    private var m4TelemetryCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("M4 GPU")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Text("\(Int(runner.status.gpu_util_pct))%")
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                Text("· \(Int(runner.status.gpu_mem_mb)) MB")
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            // Sparkline bar
            GeometryReader { geo in
                HStack(alignment: .bottom, spacing: 2) {
                    ForEach(Array(runner.gpuHistory.enumerated()), id: \.offset) { _, val in
                        let h = max(2.0, (min(val, 100.0) / 100.0) * geo.size.height)
                        RoundedRectangle(cornerRadius: 1.5)
                            .fill(val >= 85 ? Color.orange : Color.primary.opacity(0.65))
                            .frame(height: h)
                    }
                }
            }
            .frame(height: 22)

            HStack(spacing: 6) {
                statusPill(
                    label: runner.status.thermal_label,
                    ok: runner.status.thermal_state <= 1
                )
                statusPill(
                    label: runner.status.low_power_mode ? "Low Power ON" : "Full Clocks",
                    ok: !runner.status.low_power_mode
                )
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.primary.opacity(0.045))
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )
        )
    }

    private func statusPill(label: String, ok: Bool) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(ok ? Color.green : Color.orange)
                .frame(width: 6, height: 6)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .lineLimit(1)
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
    }

    // MARK: - Detail Canvas

    private func detailView(for profile: GameProfileInfo) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroCard(for: profile)

                if let banner = runner.statusBanner {
                    HStack(spacing: 8) {
                        Image(systemName: runner.isRunningGame ? "waveform" : "checkmark.circle.fill")
                            .foregroundStyle(runner.isRunningGame ? .orange : .green)
                        Text(banner)
                            .font(.system(size: 12, design: .monospaced))
                        Spacer()
                        Button(showConsole ? "Hide Console" : "Console") {
                            showConsole.toggle()
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11.5, weight: .medium))
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(Color.primary.opacity(0.05))
                    )
                }

                controllerBar
                engineAndTuningSection(for: profile)
                benchmarksSection(for: profile)

                if showConsole || !runner.consoleLog.isEmpty {
                    consoleCard
                }
            }
            .padding(22)
        }
    }

    private func heroCard(for profile: GameProfileInfo) -> some View {
        ZStack(alignment: .bottomLeading) {
            AsyncImage(url: profile.heroImageURL) { phase in
                switch phase {
                case .success(let image):
                    image
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                default:
                    LinearGradient(
                        colors: [Color.black.opacity(0.85), Color.gray.opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                }
            }
            .frame(height: 205)
            .clipped()

            LinearGradient(
                colors: [.clear, .black.opacity(0.45), .black.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        badgeTag("APPID \(profile.appid)")
                        badgeTag(profile.engine.uppercased())
                        badgeTag(profile.installed ? "INSTALLED" : "NOT INSTALLED")
                    }
                    Text(profile.name)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(.white)
                    Text("Target: Locked \(profile.target_fps) FPS · \(runner.launchOptions.mode.subtitle)")
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.78))
                }

                Spacer()

                if runner.isRunningGame {
                    Button {
                        runner.stopRunningGame()
                    } label: {
                        Label("Stop", systemImage: "stop.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.red)
                } else {
                    Button {
                        runner.launchSelectedGame()
                    } label: {
                        Label("Play \(profile.name)", systemImage: "play.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.white)
                    .foregroundStyle(.black)
                    .disabled(!profile.installed)
                }
            }
            .padding(20)
        }
        .frame(height: 205)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.primary.opacity(0.12), lineWidth: 1)
        )
    }

    private func badgeTag(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.9))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(Capsule().fill(.white.opacity(0.16)))
    }

    // MARK: - Live Controller Tester Bar

    private var controllerBar: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 36, height: 36)
                Image(systemName: "gamecontroller")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(runner.connectedControllers.isEmpty ? Color.secondary : Color.green)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(
                    runner.connectedControllers.isEmpty
                        ? "No Bluetooth / USB Controller Detected"
                        : runner.connectedControllers.joined(separator: " · ")
                )
                .font(.system(size: 13, weight: .semibold))
                Text(
                    runner.connectedControllers.isEmpty
                        ? "Turn on your Xbox or PlayStation controller before clicking Play."
                        : "Live test: move left stick or press A / B / X / Y (Steam Input should be OFF for local co-op)."
                )
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            }

            Spacer()

            if !runner.connectedControllers.isEmpty {
                HStack(spacing: 12) {
                    // Live Left Stick Mini Visualizer
                    ZStack {
                        Circle()
                            .stroke(Color.primary.opacity(0.18), lineWidth: 1.2)
                            .frame(width: 32, height: 32)
                        Circle()
                            .fill(Color.green)
                            .frame(width: 8, height: 8)
                            .offset(x: runner.stickX * 11, y: -runner.stickY * 11)
                    }
                    VStack(alignment: .trailing, spacing: 1) {
                        Text("BUTTON: \(runner.lastControllerButton)")
                            .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                        Text(String(format: "X:%+.2f Y:%+.2f", runner.stickX, runner.stickY))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(14)
        .background(cardBackground)
    }

    // MARK: - Engine & Tuning Controls

    private func engineAndTuningSection(for profile: GameProfileInfo) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("ENGINE & M4 TUNING")
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)

            // 4 Engine Mode Cards
            HStack(spacing: 10) {
                ForEach(EngineMode.allCases) { mode in
                    let active = runner.launchOptions.mode == mode
                    Button {
                        runner.launchOptions.mode = mode
                        runner.launchOptions.forceDx12 = (mode == .metal4)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(mode.title)
                                    .font(.system(size: 13, weight: .semibold))
                                Spacer()
                                if active {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 12))
                                }
                            }
                            Text(mode.subtitle)
                                .font(.system(size: 10.5))
                                .foregroundStyle(active ? Color.primary.opacity(0.8) : Color.secondary)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(active ? Color.primary.opacity(0.11) : Color.primary.opacity(0.035))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .stroke(active ? Color.primary.opacity(0.4) : Color.primary.opacity(0.08), lineWidth: 1)
                                )
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            // Resolution, Frame Pacer, MetalFX, and Feature Toggles
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 10) {
                    Picker("Resolution", selection: $runner.launchOptions.resolution) {
                        Text("1080p (1920x1080)").tag("1920x1080")
                        Text("900p (1600x900)").tag("1600x900")
                        Text("1440p (2560x1440)").tag("2560x1440")
                        Text("Native Display").tag("Native")
                    }
                    .pickerStyle(.menu)

                    Picker("Frame Pacer", selection: $runner.launchOptions.paceFps) {
                        Text("60 FPS Locked (Mach Pacer)").tag(60)
                        Text("120 FPS (ProMotion XDR)").tag(120)
                        Text("Uncapped (Benchmark)").tag(0)
                    }
                    .pickerStyle(.menu)

                    if runner.launchOptions.mode == .dxmt {
                        Picker("MetalFX Spatial", selection: $runner.launchOptions.metalfxScale) {
                            Text("Off (Native)").tag(1.0)
                            Text("1.3x Quality").tag(1.3)
                            Text("1.5x Performance").tag(1.5)
                        }
                        .pickerStyle(.menu)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 8) {
                    Toggle("Safe GPU Guard (pause background browser GPU)", isOn: $runner.launchOptions.gpuGuard)
                    Toggle("Apple Metal Performance HUD", isOn: $runner.launchOptions.metalHud)
                    Toggle("Keep live Windows Steam running (--keep-steam)", isOn: $runner.launchOptions.keepSteam)
                    Toggle("Low FX Preset (higher 1% lows)", isOn: $runner.launchOptions.lowFx)
                    if runner.launchOptions.mode == .metal4 {
                        Toggle("Force DirectX 12 (-dx12 -> Metal 4)", isOn: $runner.launchOptions.forceDx12)
                    }
                }
                .toggleStyle(.checkbox)
                .font(.system(size: 12.5))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(cardBackground)
        }
    }

    // MARK: - Benchmarks Section

    private func benchmarksSection(for profile: GameProfileInfo) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("RECORDED BENCHMARKS")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Refresh") {
                    runner.refreshBenchmarks(for: profile.appid)
                }
                .buttonStyle(.borderless)
                .font(.system(size: 11.5))
            }

            if let best = runner.benchmarks.max(by: { $0.avg_fps < $1.avg_fps }), best.hud_samples > 0 {
                HStack(spacing: 12) {
                    kpiCard(kicker: "BEST AVG FPS", value: String(format: "%.1f", best.avg_fps), unit: "FPS", sub: "\(best.mode.uppercased()) · \(best.render_res)")
                    kpiCard(kicker: "1% LOW", value: String(format: "%.1f", best.low_1pct_fps), unit: "FPS", sub: "p95 \(String(format: "%.1f", best.p95_ft_ms)) ms · \(best.stutter_frames) stutters")
                    kpiCard(kicker: "M4 GPU / RAM", value: String(format: "%.0f", best.avg_gpu_pct), unit: "%", sub: "Peak RSS \(Int(best.peak_wine_rss_mb)) MB")
                }
            }

            if runner.benchmarks.isEmpty {
                Text("No recorded runs for \(profile.name) yet. Click Play to capture nanosecond Metal frametimes automatically.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(cardBackground)
            } else {
                VStack(spacing: 0) {
                    HStack {
                        Text("MODE").frame(width: 68, alignment: .leading)
                        Text("RES").frame(width: 82, alignment: .leading)
                        Text("AVG").frame(width: 58, alignment: .trailing)
                        Text("1% LOW").frame(width: 64, alignment: .trailing)
                        Text("p95 ms").frame(width: 64, alignment: .trailing)
                        Text("GPU").frame(width: 52, alignment: .trailing)
                        Text("RAM").frame(width: 66, alignment: .trailing)
                        Text("NOTES").frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 10)
                    }
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)

                    Divider()

                    ForEach(runner.benchmarks) { row in
                        HStack {
                            Text(row.mode.uppercased())
                                .fontWeight(.semibold)
                                .foregroundStyle(row.passed60 ? Color.green : Color.primary)
                                .frame(width: 68, alignment: .leading)
                            Text(row.render_res.isEmpty ? "-" : row.render_res)
                                .frame(width: 82, alignment: .leading)
                            Text(String(format: "%.1f", row.avg_fps))
                                .fontWeight(.semibold)
                                .frame(width: 58, alignment: .trailing)
                            Text(String(format: "%.1f", row.low_1pct_fps))
                                .frame(width: 64, alignment: .trailing)
                            Text(String(format: "%.1f", row.p95_ft_ms))
                                .frame(width: 64, alignment: .trailing)
                            Text(String(format: "%.0f%%", row.avg_gpu_pct))
                                .frame(width: 52, alignment: .trailing)
                            Text("\(Int(row.peak_wine_rss_mb)) MB")
                                .frame(width: 66, alignment: .trailing)
                            Text(row.notes)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.leading, 10)
                        }
                        .font(.system(size: 11.5, design: .monospaced))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        Divider()
                    }
                }
                .background(cardBackground)
            }
        }
    }

    private func kpiCard(kicker: String, value: String, unit: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(kicker)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                .foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                Text(unit)
                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Text(sub)
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var consoleCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("LIVE RUNTIME LOG")
                    .font(.system(size: 10.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Clear") { runner.consoleLog = "" }
                    .buttonStyle(.borderless)
                    .font(.system(size: 11))
            }
            ScrollView {
                Text(runner.consoleLog.isEmpty ? "Ready." : runner.consoleLog)
                    .font(.system(size: 11, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(height: 150)
        }
        .padding(14)
        .background(cardBackground)
    }

    private var emptyDetailView: some View {
        VStack(spacing: 10) {
            Image(systemName: "gamecontroller")
                .font(.system(size: 36))
                .foregroundStyle(.secondary)
            Text("Select or add a Steam game profile")
                .font(.headline)
            Button("Add Steam Game") { showAddGameSheet = true }
                .buttonStyle(.borderedProminent)
        }
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Color.primary.opacity(0.04))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
    }
}

struct AddGameSheet: View {
    @ObservedObject var runner: RunnerService
    @Binding var isPresented: Bool

    @State private var appid = ""
    @State private var name = ""
    @State private var engine = "Unreal Engine 4"
    @State private var backend: EngineMode = .dxmt

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add Steam Game Profile")
                .font(.title3.bold())
            Text("Creates a validated profiles/<appid>.toml recipe ready for m4run or your AI agent.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Form {
                TextField("Steam AppID (e.g. 1426210)", text: $appid)
                TextField("Game Title", text: $name)
                Picker("Engine", selection: $engine) {
                    Text("Unreal Engine 4").tag("Unreal Engine 4")
                    Text("Unreal Engine 5").tag("Unreal Engine 5")
                    Text("Unity").tag("Unity")
                    Text("RE Engine").tag("RE Engine")
                    Text("Custom").tag("Custom")
                }
                Picker("Default Backend", selection: $backend) {
                    Text("DXMT + MSync (DX11)").tag(EngineMode.dxmt)
                    Text("D3DMetal 4 + DX12").tag(EngineMode.metal4)
                }
            }
            .formStyle(.grouped)

            HStack {
                Spacer()
                Button("Cancel") { isPresented = false }
                Button("Create Profile") {
                    runner.addNewGameProfile(appid: appid, name: name, engine: engine, backend: backend)
                    isPresented = false
                }
                .buttonStyle(.borderedProminent)
                .disabled(appid.isEmpty || name.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 420)
    }
}
