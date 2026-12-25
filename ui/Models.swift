import Foundation

struct EngineStatusFlags: Codable, Hashable {
    let raw: Bool
    let dxmt: Bool
    let tuned: Bool
    let metal4: Bool
}

struct SystemStatus: Codable, Hashable {
    let gpu_util_pct: Double
    let renderer_pct: Double
    let tiler_pct: Double
    let gpu_mem_mb: Double
    let thermal_state: Int
    let thermal_label: String
    let low_power_mode: Bool
    let wine_active: Bool
    let engines: EngineStatusFlags

    static let empty = SystemStatus(
        gpu_util_pct: 0,
        renderer_pct: 0,
        tiler_pct: 0,
        gpu_mem_mb: 0,
        thermal_state: 0,
        thermal_label: "Nominal",
        low_power_mode: false,
        wine_active: false,
        engines: EngineStatusFlags(raw: false, dxmt: false, tuned: false, metal4: false)
    )
}

struct GameProfileInfo: Codable, Identifiable, Hashable {
    let appid: String
    let name: String
    let engine: String
    let graphics_api: String
    let preferred_backend: String
    let sync: String
    let target_fps: Int
    let internal_res: String
    let metalfx_scale: Double
    let direct_launch: Bool
    let uncap_displaysync: Bool
    let triple_buffer: Bool
    let ignore_barriers: Bool
    let status: String
    let installed: Bool

    var id: String { appid }

    var heroImageURL: URL? {
        URL(string: "https://cdn.cloudflare.steamstatic.com/steam/apps/\(appid)/library_hero.jpg")
    }

    var headerImageURL: URL? {
        URL(string: "https://cdn.cloudflare.steamstatic.com/steam/apps/\(appid)/header.jpg")
    }
}

struct BenchmarkRow: Codable, Identifiable, Hashable {
    let appid: String
    let game_name: String
    let mode: String
    let timestamp: UInt64
    let duration_s: Double
    let hud_samples: Int
    let render_res: String
    let avg_fps: Double
    let low_1pct_fps: Double
    let low_01pct_fps: Double
    let avg_ft_ms: Double
    let p50_ft_ms: Double
    let p95_ft_ms: Double
    let p99_ft_ms: Double
    let stutter_frames: Int
    let avg_gpu_pct: Double
    let peak_gpu_pct: Double
    let avg_gpu_mem_mb: Double
    let avg_wine_cpu_pct: Double
    let peak_wine_rss_mb: Double
    let avg_steam_rss_mb: Double
    let notes: String

    var id: String { "\(appid)-\(mode)-\(timestamp)" }

    var passed60: Bool {
        avg_fps >= 58.0 && p95_ft_ms <= 20.5 && hud_samples > 0
    }
}

enum EngineMode: String, CaseIterable, Identifiable {
    case dxmt = "dxmt"
    case metal4 = "metal4"
    case tuned = "tuned"
    case raw = "raw"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dxmt: return "DXMT + MSync"
        case .metal4: return "Metal 4 + DX12"
        case .tuned: return "D3DMetal 3"
        case .raw: return "Raw Wine"
        }
    }

    var subtitle: String {
        switch self {
        case .dxmt: return "1-Hop DX11 -> Metal · Wine 10 · Mach MSync"
        case .metal4: return "1-Hop DX12 -> Metal 4 · D3DM_MTL4=1"
        case .tuned: return "Apple D3DMetal 3.0 · ESync"
        case .raw: return "Stock Wine 11.23 baseline"
        }
    }
}

struct LaunchOptions: Equatable {
    var mode: EngineMode = .dxmt
    var resolution: String = "1920x1080"
    var paceFps: Int = 60 // 0 = uncapped, 60 = locked 60, 120 = ProMotion
    var metalfxScale: Double = 1.0 // 1.0 = off, 1.3, 1.5
    var gpuGuard: Bool = true
    var metalHud: Bool = true
    var keepSteam: Bool = true
    var lowFx: Bool = false
    var forceDx12: Bool = false
    var notes: String = ""
}
