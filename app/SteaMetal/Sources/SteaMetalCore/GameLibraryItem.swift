import SwiftUI
import AppKit

// MARK: - Game Cover Artwork Specification

public enum GameCoverMotif: String, Sendable, Equatable, CaseIterable {
    case itTakesTwo
    case deathsDoor
    case hollowKnight
    case hades2
    case peak
    case ring
    case cards
    case portal
    case cyber
    case wisp
    case valley
    case prism
}

public struct GameCoverSpec: Sendable, Equatable {
    public let bgTopHex: UInt32
    public let bgBottomHex: UInt32
    public let accentPrimaryHex: UInt32
    public let accentSecondaryHex: UInt32
    public let motif: GameCoverMotif

    public init(
        bgTopHex: UInt32,
        bgBottomHex: UInt32,
        accentPrimaryHex: UInt32,
        accentSecondaryHex: UInt32,
        motif: GameCoverMotif
    ) {
        self.bgTopHex = bgTopHex
        self.bgBottomHex = bgBottomHex
        self.accentPrimaryHex = accentPrimaryHex
        self.accentSecondaryHex = accentSecondaryHex
        self.motif = motif
    }
}

// MARK: - Game Library Model

public struct GameLibraryItem: Sendable, Identifiable, Equatable {
    public let id: String
    public let title: String
    public let installed: Bool
    public let tag: String
    public let fpsLabel: String
    public let engineLabel: String
    public let resolutionLabel: String
    public let sizeLabel: String
    public let playedDetail: String
    public let metaSummary: String
    public let cover: GameCoverSpec
    public let localArtworkURL: URL?
    /// Loop 09: Precomputed lowercased search string eliminating per-keystroke allocations.
    public let searchIndex: String

    public init(
        id: String,
        title: String,
        installed: Bool,
        tag: String,
        fpsLabel: String,
        engineLabel: String,
        resolutionLabel: String,
        sizeLabel: String,
        playedDetail: String,
        metaSummary: String,
        cover: GameCoverSpec,
        localArtworkURL: URL? = nil
    ) {
        self.id = id
        self.title = title
        self.installed = installed
        self.tag = tag
        self.fpsLabel = fpsLabel
        self.engineLabel = engineLabel
        self.resolutionLabel = resolutionLabel
        self.sizeLabel = sizeLabel
        self.playedDetail = playedDetail
        self.metaSummary = metaSummary
        self.cover = cover
        self.localArtworkURL = localArtworkURL
        self.searchIndex = "\(title) \(tag) \(engineLabel) \(fpsLabel) \(resolutionLabel)".lowercased()
    }

    public var primaryActionLabel: String {
        installed ? "Play" : "Install"
    }

    public var playedShortLabel: String {
        if let range = playedDetail.range(of: " · ") {
            return String(playedDetail[..<range.lowerBound])
        }
        return playedDetail
    }

    public var carouselMetaLine: String {
        "\(metaSummary) · \(playedShortLabel)"
    }

    /// On-demand Info Whisper Pill copy revealed only when the user opens the [i] button.
    public var infoSummary: String {
        if installed {
            return "\(fpsLabel) · \(engineLabel) · \(resolutionLabel) · \(sizeLabel) · \(playedShortLabel)"
        }
        return "Steam Cloud · \(sizeLabel) · \(engineLabel) · \(fpsLabel)"
    }

    /// Compact eyebrow shown inside All Games grid cards.
    public var gridEyebrowLine: String {
        if installed {
            return "\(fpsLabel) · \(resolutionLabel)"
        }
        return "Cloud · \(sizeLabel)"
    }
}

// MARK: - All Games Library Filtering & Instant Search

public enum GameLibraryFilter: String, CaseIterable, Sendable, Identifiable {
    case all = "All"
    case installed = "Installed"
    case cloud = "Cloud"

    public var id: String { rawValue }
}

public struct IndexedGameLibraryItem: Sendable, Identifiable, Equatable {
    public let index: Int
    public let game: GameLibraryItem

    public var id: String { game.id }

    public init(index: Int, game: GameLibraryItem) {
        self.index = index
        self.game = game
    }
}

public enum GameLibrarySearchEngine {
    public static func filter(
        games: [GameLibraryItem],
        filter: GameLibraryFilter,
        query: String
    ) -> [IndexedGameLibraryItem] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        return games.enumerated().compactMap { idx, game in
            switch filter {
            case .all:
                break
            case .installed:
                guard game.installed else { return nil }
            case .cloud:
                guard !game.installed else { return nil }
            }

            if !trimmed.isEmpty {
                guard game.searchIndex.contains(trimmed) else { return nil }
            }

            return IndexedGameLibraryItem(index: idx, game: game)
        }
    }

    public static func countLabel(for count: Int) -> String {
        count == 1 ? "1 game" : "\(count) games"
    }

    public static func searchPlaceholder(for totalGamesCount: Int) -> String {
        totalGamesCount == 1 ? "Search 1 Steam game..." : "Search \(totalGamesCount) Steam games..."
    }

    public struct EmptyStateCopy: Sendable, Equatable {
        public let message: String
        public let resetButtonTitle: String?

        public init(message: String, resetButtonTitle: String?) {
            self.message = message
            self.resetButtonTitle = resetButtonTitle
        }
    }

    public static func emptyStateCopy(filter: GameLibraryFilter, query: String) -> EmptyStateCopy {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return EmptyStateCopy(
                message: "No games match \"\(trimmed)\".",
                resetButtonTitle: "Clear search"
            )
        }
        switch filter {
        case .cloud:
            return EmptyStateCopy(
                message: "No cloud-only games in your library.",
                resetButtonTitle: "Show all"
            )
        case .installed:
            return EmptyStateCopy(
                message: "No installed games yet.",
                resetButtonTitle: "Show all"
            )
        case .all:
            return EmptyStateCopy(
                message: "Your library is empty.",
                resetButtonTitle: nil
            )
        }
    }
}

// MARK: - Catalog & Local Steam Artwork Discovery

public enum GameLibraryCatalog {
    /// Discovers cached local Steam header or hero artwork without requiring network access.
    public static func discoverLocalArtworkURL(appId: String) -> URL? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser
        let candidates = [
            home.appendingPathComponent(".m4run/art/\(appId)_hero.jpg"),
            home.appendingPathComponent(".m4run/art/\(appId).jpg"),
            home.appendingPathComponent("Library/Application Support/Steam/appcache/librarycache/\(appId)_library_hero.jpg"),
            home.appendingPathComponent("Library/Application Support/Steam/appcache/librarycache/\(appId)_header.jpg"),
            home.appendingPathComponent("Library/Application Support/Steam/appcache/librarycache/\(appId)/library_hero.jpg"),
            home.appendingPathComponent("Library/Application Support/Steam/appcache/librarycache/\(appId)/header.jpg")
        ]
        return candidates.first { fm.fileExists(atPath: $0.path) }
    }

    /// Resolves a game's procedural cover spec by Steam AppID for miniature ring artwork.
    public static func coverSpec(forAppID appID: Int) -> GameCoverSpec {
        let key = String(appID)
        let games = defaultGames(resolveLocalArt: false)
        if let match = games.first(where: { $0.id == key }) {
            return match.cover
        }
        return games[0].cover
    }

    public static func defaultGames(resolveLocalArt: Bool = true) -> [GameLibraryItem] {
        let specs: [(String, String, Bool, String, String, String, String, String, String, String, GameCoverSpec)] = [
            (
                "1426210", "It Takes Two", true, "Co-op", "60 FPS", "DXMT + MSync", "1080p", "48.4 GB",
                "Played today · 14.2 hrs", "60 FPS · DXMT + MSync · 1080p",
                GameCoverSpec(bgTopHex: 0x162238, bgBottomHex: 0x351E28, accentPrimaryHex: 0xF4A94B, accentSecondaryHex: 0x58B4FF, motif: .itTakesTwo)
            ),
            (
                "894020", "Death's Door", true, "Action", "60 FPS", "DXMT + MSync", "1440p", "5.8 GB",
                "2 days ago · 8.6 hrs", "60 FPS · DXMT + MSync · 1440p",
                GameCoverSpec(bgTopHex: 0x0E1219, bgBottomHex: 0x1B222E, accentPrimaryHex: 0xEDF2F8, accentSecondaryHex: 0xE64D5E, motif: .deathsDoor)
            ),
            (
                "367520", "Hollow Knight", true, "Metroidvania", "120 FPS", "Native Metal", "1440p", "9.2 GB",
                "5 days ago · 31.4 hrs", "120 FPS · Native Metal · 1440p",
                GameCoverSpec(bgTopHex: 0x0B1120, bgBottomHex: 0x090D16, accentPrimaryHex: 0x8BB8E8, accentSecondaryHex: 0xE8F1FB, motif: .hollowKnight)
            ),
            (
                "1145350", "Hades II", true, "Roguelike", "120 FPS", "DXMT + MSync", "1440p", "11.6 GB",
                "Last week · 22.0 hrs", "120 FPS · DXMT + MSync · 1440p",
                GameCoverSpec(bgTopHex: 0x140C1C, bgBottomHex: 0x0B1416, accentPrimaryHex: 0x53EBB6, accentSecondaryHex: 0xE9C983, motif: .hades2)
            ),
            (
                "504230", "Celeste", true, "Platformer", "120 FPS", "Native Metal", "1440p", "1.2 GB",
                "2 weeks ago · 19.5 hrs", "120 FPS · Native Metal · 1440p",
                GameCoverSpec(bgTopHex: 0x17152E, bgBottomHex: 0x2D1B3D, accentPrimaryHex: 0xFF6B9D, accentSecondaryHex: 0x6EC6FF, motif: .peak)
            ),
            (
                "1245620", "Elden Ring", true, "Action RPG", "60 FPS", "D3DMetal 4", "1080p", "60.2 GB",
                "2 weeks ago · 64.1 hrs", "60 FPS · D3DMetal 4 · 1080p",
                GameCoverSpec(bgTopHex: 0x13110D, bgBottomHex: 0x241D12, accentPrimaryHex: 0xE5B869, accentSecondaryHex: 0xF5D796, motif: .ring)
            ),
            (
                "2379780", "Balatro", true, "Card", "120 FPS", "Native Metal", "1440p", "0.2 GB",
                "3 weeks ago · 42.8 hrs", "120 FPS · Native Metal · 1440p",
                GameCoverSpec(bgTopHex: 0x101A28, bgBottomHex: 0x23121B, accentPrimaryHex: 0xFF5C6C, accentSecondaryHex: 0x4CC2FF, motif: .cards)
            ),
            (
                "620", "Portal 2", true, "Co-op", "120 FPS", "DXMT + MSync", "1440p", "12.4 GB",
                "Last month · 16.0 hrs", "120 FPS · DXMT + MSync · 1440p",
                GameCoverSpec(bgTopHex: 0x0F151D, bgBottomHex: 0x18212D, accentPrimaryHex: 0x2CB8FF, accentSecondaryHex: 0xFF8D3B, motif: .portal)
            ),
            (
                "1091500", "Cyberpunk 2077", false, "Open World", "60 FPS", "D3DMetal 4", "1080p", "70.1 GB",
                "Steam Cloud · 70.1 GB", "Ready to install · D3DMetal 4 · 60 FPS",
                GameCoverSpec(bgTopHex: 0x120F1E, bgBottomHex: 0x1D1420, accentPrimaryHex: 0xFCEE09, accentSecondaryHex: 0x00F0FF, motif: .cyber)
            ),
            (
                "1057090", "Ori and the Will of the Wisps", false, "Platformer", "120 FPS", "DXMT + MSync", "1440p", "15.4 GB",
                "Steam Cloud · 15.4 GB", "Ready to install · DXMT + MSync · 120 FPS",
                GameCoverSpec(bgTopHex: 0x0C1824, bgBottomHex: 0x152B3B, accentPrimaryHex: 0x7CE2FF, accentSecondaryHex: 0xB8F2FF, motif: .wisp)
            ),
            (
                "413150", "Stardew Valley", false, "Co-op", "120 FPS", "Native Metal", "1440p", "0.7 GB",
                "Steam Cloud · 0.7 GB", "Ready to install · Native Metal · 120 FPS",
                GameCoverSpec(bgTopHex: 0x142228, bgBottomHex: 0x1F3528, accentPrimaryHex: 0xF6C967, accentSecondaryHex: 0x69C786, motif: .valley)
            ),
            (
                "870780", "Control", false, "Action", "60 FPS", "D3DMetal 4", "1080p", "42.0 GB",
                "Steam Cloud · 42.0 GB", "Ready to install · D3DMetal 4 · 60 FPS",
                GameCoverSpec(bgTopHex: 0x151518, bgBottomHex: 0x261216, accentPrimaryHex: 0xFF4A57, accentSecondaryHex: 0xD9DCE2, motif: .prism)
            )
        ]

        return specs.map { row in
            GameLibraryItem(
                id: row.0,
                title: row.1,
                installed: row.2,
                tag: row.3,
                fpsLabel: row.4,
                engineLabel: row.5,
                resolutionLabel: row.6,
                sizeLabel: row.7,
                playedDetail: row.8,
                metaSummary: row.9,
                cover: row.10,
                localArtworkURL: resolveLocalArt ? discoverLocalArtworkURL(appId: row.0) : nil
            )
        }
    }
}

// MARK: - Native 16:9 Game Cover Artwork Renderer

/// Renders local cached Steam artwork when present (outside deterministic snapshots),
/// or crisp native Retina vector artwork matching the SteaMetal art system.
public struct GameCoverArtView: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot
    public let cover: GameCoverSpec
    public let localArtworkURL: URL?

    public init(game: GameLibraryItem) {
        self.cover = game.cover
        self.localArtworkURL = game.localArtworkURL
    }

    public init(cover: GameCoverSpec, localArtworkURL: URL? = nil) {
        self.cover = cover
        self.localArtworkURL = localArtworkURL
    }

    public var body: some View {
        if !isSnapshot, let url = localArtworkURL, let nsImage = NSImage(contentsOf: url) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            ProceduralCoverCanvas(spec: cover)
        }
    }
}

private struct ProceduralCoverCanvas: View {
    let spec: GameCoverSpec

    var body: some View {
        Canvas { context, size in
            // Canonical 1200x750 aspect-fill mapping so all motifs preserve exact proportions
            let srcW: CGFloat = 1200
            let srcH: CGFloat = 750
            let scale = max(size.width / srcW, size.height / srcH)
            let dx = (size.width - srcW * scale) * 0.5
            let dy = (size.height - srcH * scale) * 0.5

            context.translateBy(x: dx, y: dy)
            context.scaleBy(x: scale, y: scale)

            let fullRect = CGRect(x: 0, y: 0, width: srcW, height: srcH)
            let bg1 = Color(hex: spec.bgTopHex)
            let bg2 = Color(hex: spec.bgBottomHex)
            let accent1 = Color(hex: spec.accentPrimaryHex)
            let accent2 = Color(hex: spec.accentSecondaryHex)

            context.fill(
                Path(fullRect),
                with: .linearGradient(
                    Gradient(colors: [bg1, bg2]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: srcW, y: srcH)
                )
            )

            switch spec.motif {
            case .itTakesTwo:
                drawItTakesTwo(in: &context, rect: fullRect, accent1: accent1, accent2: accent2)
            case .deathsDoor:
                drawDeathsDoor(in: &context, rect: fullRect, accent1: accent1, accent2: accent2)
            case .hollowKnight:
                drawHollowKnight(in: &context, rect: fullRect)
            case .hades2:
                drawHades2(in: &context, rect: fullRect)
            case .peak:
                drawPeak(in: &context, accent1: accent1, accent2: accent2)
            case .ring:
                drawRing(in: &context, accent1: accent1, accent2: accent2)
            case .cards:
                drawCards(in: &context, accent1: accent1, accent2: accent2)
            case .portal:
                drawPortal(in: &context, accent1: accent1, accent2: accent2)
            case .cyber:
                drawCyber(in: &context, accent1: accent1, accent2: accent2)
            case .wisp:
                drawWisp(in: &context, accent1: accent1, accent2: accent2)
            case .valley:
                drawValley(in: &context, accent1: accent1, accent2: accent2)
            case .prism:
                drawPrism(in: &context, accent1: accent1, accent2: accent2)
            }
        }
    }

    private func drawItTakesTwo(
        in context: inout GraphicsContext,
        rect: CGRect,
        accent1: Color,
        accent2: Color
    ) {
        // Dual warm-amber and sky-cobalt atmospheric workshop light blooms
        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [accent1.opacity(0.36), accent1.opacity(0.08), .clear]),
                center: CGPoint(x: 370, y: 310),
                startRadius: 20,
                endRadius: 520
            )
        )
        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [accent2.opacity(0.32), accent2.opacity(0.08), .clear]),
                center: CGPoint(x: 840, y: 310),
                startRadius: 20,
                endRadius: 520
            )
        )

        // Paired interlocking orbit rings representing split-screen co-op synergy
        let leftOrbit = Path(ellipseIn: CGRect(x: 245, y: 145, width: 410, height: 410))
        let rightOrbit = Path(ellipseIn: CGRect(x: 545, y: 145, width: 410, height: 410))
        context.stroke(leftOrbit, with: .color(accent1.opacity(0.74)), lineWidth: 5)
        context.stroke(rightOrbit, with: .color(accent2.opacity(0.74)), lineWidth: 5)

        // Warm amber left figure emblem & cool cobalt right figure emblem
        context.fill(Path(ellipseIn: CGRect(x: 382, y: 270, width: 136, height: 136)), with: .color(accent1.opacity(0.22)))
        context.fill(Path(ellipseIn: CGRect(x: 682, y: 270, width: 136, height: 136)), with: .color(accent2.opacity(0.22)))
        context.fill(Path(ellipseIn: CGRect(x: 414, y: 302, width: 72, height: 72)), with: .color(accent1.opacity(0.92)))
        context.fill(Path(ellipseIn: CGRect(x: 714, y: 302, width: 72, height: 72)), with: .color(accent2.opacity(0.92)))

        // Central bridge arc linking the two halves
        var bridge = Path()
        bridge.move(to: CGPoint(x: 450, y: 338))
        bridge.addQuadCurve(to: CGPoint(x: 750, y: 338), control: CGPoint(x: 600, y: 222))
        context.stroke(
            bridge,
            with: .linearGradient(
                Gradient(colors: [accent1, .white.opacity(0.95), accent2]),
                startPoint: CGPoint(x: 450, y: 338),
                endPoint: CGPoint(x: 750, y: 338)
            ),
            style: StrokeStyle(lineWidth: 6, lineCap: .round)
        )

        // Grounded lower stage hills
        var hill = Path()
        hill.move(to: CGPoint(x: 0, y: 585))
        hill.addQuadCurve(to: CGPoint(x: 600, y: 515), control: CGPoint(x: 310, y: 485))
        hill.addQuadCurve(to: CGPoint(x: 1200, y: 575), control: CGPoint(x: 900, y: 545))
        hill.addLine(to: CGPoint(x: 1200, y: 750))
        hill.addLine(to: CGPoint(x: 0, y: 750))
        hill.closeSubpath()
        context.fill(hill, with: .color(Color(hex: 0x0C101C, opacity: 0.68)))
    }

    private func drawDeathsDoor(
        in context: inout GraphicsContext,
        rect: CGRect,
        accent1: Color,
        accent2: Color
    ) {
        // Luminous white doorway aura against cold monochrome ink
        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [accent1.opacity(0.28), accent1.opacity(0.06), .clear]),
                center: CGPoint(x: 600, y: 360),
                startRadius: 10,
                endRadius: 430
            )
        )

        // Tall luminous portal doorframe
        let doorRect = CGRect(x: 500, y: 155, width: 200, height: 390)
        context.fill(Path(roundedRect: doorRect, cornerRadius: 8), with: .color(accent1.opacity(0.92)))

        // Perspective light spill on the stone floor
        var spill = Path()
        spill.move(to: CGPoint(x: 500, y: 545))
        spill.addLine(to: CGPoint(x: 700, y: 545))
        spill.addLine(to: CGPoint(x: 840, y: 750))
        spill.addLine(to: CGPoint(x: 360, y: 750))
        spill.closeSubpath()
        context.fill(
            spill,
            with: .linearGradient(
                Gradient(colors: [accent1.opacity(0.32), accent1.opacity(0.02)]),
                startPoint: CGPoint(x: 600, y: 545),
                endPoint: CGPoint(x: 600, y: 750)
            )
        )

        // Small reaper silhouette standing before the door with crimson soul blade
        var cloak = Path()
        cloak.move(to: CGPoint(x: 600, y: 405))
        cloak.addLine(to: CGPoint(x: 644, y: 545))
        cloak.addLine(to: CGPoint(x: 556, y: 545))
        cloak.closeSubpath()
        context.fill(cloak, with: .color(Color(hex: 0x0E1219)))
        context.fill(Path(ellipseIn: CGRect(x: 576, y: 378, width: 48, height: 48)), with: .color(Color(hex: 0x0E1219)))

        var blade = Path()
        blade.move(to: CGPoint(x: 632, y: 458))
        blade.addLine(to: CGPoint(x: 752, y: 396))
        context.stroke(blade, with: .color(accent2.opacity(0.94)), style: StrokeStyle(lineWidth: 7, lineCap: .round))
    }

    private func drawHollowKnight(in context: inout GraphicsContext, rect: CGRect) {
        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [Color(hex: 0x8BB8E8, opacity: 0.28), Color(hex: 0x3C608F, opacity: 0.08), .clear]),
                center: CGPoint(x: 600, y: 345),
                startRadius: 10,
                endRadius: 520
            )
        )

        // Hallownest cathedral arch
        var arch = Path()
        arch.move(to: CGPoint(x: 180, y: 750))
        arch.addLine(to: CGPoint(x: 180, y: 340))
        arch.addCurve(to: CGPoint(x: 600, y: 110), control1: CGPoint(x: 180, y: 180), control2: CGPoint(x: 420, y: 110))
        arch.addCurve(to: CGPoint(x: 1020, y: 340), control1: CGPoint(x: 780, y: 110), control2: CGPoint(x: 1020, y: 180))
        arch.addLine(to: CGPoint(x: 1020, y: 750))
        context.stroke(arch, with: .color(Color(hex: 0x8BB8E8, opacity: 0.14)), lineWidth: 3)

        // Vessel mask
        var mask = Path()
        mask.move(to: CGPoint(x: 510, y: 310))
        mask.addCurve(to: CGPoint(x: 558, y: 188), control1: CGPoint(x: 515, y: 245), control2: CGPoint(x: 538, y: 202))
        mask.addCurve(to: CGPoint(x: 566, y: 300), control1: CGPoint(x: 550, y: 232), control2: CGPoint(x: 552, y: 272))
        mask.addLine(to: CGPoint(x: 634, y: 300))
        mask.addCurve(to: CGPoint(x: 642, y: 188), control1: CGPoint(x: 648, y: 272), control2: CGPoint(x: 650, y: 232))
        mask.addCurve(to: CGPoint(x: 690, y: 310), control1: CGPoint(x: 662, y: 202), control2: CGPoint(x: 685, y: 245))
        mask.addCurve(to: CGPoint(x: 678, y: 424), control1: CGPoint(x: 704, y: 338), control2: CGPoint(x: 706, y: 392))
        mask.addCurve(to: CGPoint(x: 600, y: 456), control1: CGPoint(x: 654, y: 446), control2: CGPoint(x: 626, y: 456))
        mask.addCurve(to: CGPoint(x: 522, y: 424), control1: CGPoint(x: 574, y: 456), control2: CGPoint(x: 546, y: 446))
        mask.addCurve(to: CGPoint(x: 510, y: 310), control1: CGPoint(x: 494, y: 392), control2: CGPoint(x: 496, y: 338))
        mask.closeSubpath()
        context.fill(mask, with: .color(Color(hex: 0xE8F1FB, opacity: 0.92)))

        context.fill(Path(ellipseIn: CGRect(x: 547, y: 340, width: 38, height: 52)), with: .color(Color(hex: 0x0B1120)))
        context.fill(Path(ellipseIn: CGRect(x: 615, y: 340, width: 38, height: 52)), with: .color(Color(hex: 0x0B1120)))

        var cloak = Path()
        cloak.move(to: CGPoint(x: 524, y: 468))
        cloak.addCurve(to: CGPoint(x: 676, y: 468), control1: CGPoint(x: 558, y: 454), control2: CGPoint(x: 642, y: 454))
        cloak.addLine(to: CGPoint(x: 718, y: 660))
        cloak.addLine(to: CGPoint(x: 600, y: 620))
        cloak.addLine(to: CGPoint(x: 482, y: 660))
        cloak.closeSubpath()
        context.fill(cloak, with: .color(Color(hex: 0x1E2D45)))
    }

    private func drawHades2(in context: inout GraphicsContext, rect: CGRect) {
        context.fill(
            Path(rect),
            with: .radialGradient(
                Gradient(colors: [Color(hex: 0x4EE6B2, opacity: 0.24), Color(hex: 0x7C4DFF, opacity: 0.10), .clear]),
                center: CGPoint(x: 648, y: 330),
                startRadius: 10,
                endRadius: 520
            )
        )

        context.stroke(
            Path(ellipseIn: CGRect(x: 410, y: 150, width: 380, height: 380)),
            with: .color(Color(hex: 0x53EBB6, opacity: 0.22)),
            lineWidth: 2.5
        )

        var spear = Path()
        spear.move(to: CGPoint(x: 600, y: 146))
        spear.addLine(to: CGPoint(x: 600, y: 534))
        spear.move(to: CGPoint(x: 488, y: 262))
        spear.addLine(to: CGPoint(x: 600, y: 374))
        spear.addLine(to: CGPoint(x: 712, y: 262))
        context.stroke(
            spear,
            with: .color(Color(hex: 0x53EBB6, opacity: 0.88)),
            style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round)
        )

        // Golden lunar crescent
        var crescent = Path()
        crescent.addArc(center: CGPoint(x: 600, y: 274), radius: 88, startAngle: .degrees(20), endAngle: .degrees(160), clockwise: false)
        crescent.addArc(center: CGPoint(x: 600, y: 256), radius: 74, startAngle: .degrees(156), endAngle: .degrees(24), clockwise: true)
        crescent.closeSubpath()
        context.fill(crescent, with: .color(Color(hex: 0xE9C983, opacity: 0.92)))

        var diamond = Path()
        diamond.move(to: CGPoint(x: 600, y: 418))
        diamond.addLine(to: CGPoint(x: 634, y: 478))
        diamond.addLine(to: CGPoint(x: 600, y: 538))
        diamond.addLine(to: CGPoint(x: 566, y: 478))
        diamond.closeSubpath()
        context.fill(diamond, with: .color(Color(hex: 0x53EBB6, opacity: 0.82)))
    }

    private func drawPeak(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        var m1 = Path()
        m1.move(to: CGPoint(x: 180, y: 750))
        m1.addLine(to: CGPoint(x: 560, y: 210))
        m1.addLine(to: CGPoint(x: 920, y: 750))
        m1.closeSubpath()
        context.fill(m1, with: .color(accent1.opacity(0.18)))

        var m2 = Path()
        m2.move(to: CGPoint(x: 460, y: 750))
        m2.addLine(to: CGPoint(x: 760, y: 310))
        m2.addLine(to: CGPoint(x: 1080, y: 750))
        m2.closeSubpath()
        context.fill(m2, with: .color(accent2.opacity(0.20)))

        context.fill(Path(ellipseIn: CGRect(x: 682, y: 132, width: 156, height: 156)), with: .color(accent1.opacity(0.74)))
    }

    private func drawRing(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        context.stroke(Path(ellipseIn: CGRect(x: 404, y: 159, width: 392, height: 392)), with: .color(accent1.opacity(0.78)), lineWidth: 6)
        context.stroke(Path(ellipseIn: CGRect(x: 474, y: 149, width: 252, height: 252)), with: .color(accent2.opacity(0.58)), lineWidth: 3.5)
        context.stroke(Path(ellipseIn: CGRect(x: 402, y: 287, width: 236, height: 236)), with: .color(accent1.opacity(0.44)), lineWidth: 3)
        context.stroke(Path(ellipseIn: CGRect(x: 562, y: 287, width: 236, height: 236)), with: .color(accent1.opacity(0.44)), lineWidth: 3)
    }

    private func drawCards(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        let cardA = Path(roundedRect: CGRect(x: 425, y: 185, width: 210, height: 310), cornerRadius: 26)
        let rotA = CGAffineTransform(translationX: 530, y: 340)
            .rotated(by: -11 * .pi / 180)
            .translatedBy(x: -530, y: -340)
        let transformedA = cardA.applying(rotA)
        context.fill(transformedA, with: .color(accent2.opacity(0.22)))
        context.stroke(transformedA, with: .color(accent2.opacity(0.48)), lineWidth: 3)

        let cardB = Path(roundedRect: CGRect(x: 520, y: 175, width: 210, height: 310), cornerRadius: 26)
        let rotB = CGAffineTransform(translationX: 625, y: 330)
            .rotated(by: 8 * .pi / 180)
            .translatedBy(x: -625, y: -330)
        let transformedB = cardB.applying(rotB)
        context.fill(transformedB, with: .color(accent1.opacity(0.24)))
        context.stroke(transformedB, with: .color(accent1.opacity(0.74)), lineWidth: 3)

        var diamond = Path()
        diamond.move(to: CGPoint(x: 625, y: 270))
        diamond.addLine(to: CGPoint(x: 670, y: 330))
        diamond.addLine(to: CGPoint(x: 625, y: 390))
        diamond.addLine(to: CGPoint(x: 580, y: 330))
        diamond.closeSubpath()
        context.fill(diamond, with: .color(accent1.opacity(0.90)))
    }

    private func drawPortal(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        context.stroke(Path(ellipseIn: CGRect(x: 355, y: 180, width: 190, height: 370)), with: .color(accent1.opacity(0.88)), lineWidth: 10)
        context.stroke(Path(ellipseIn: CGRect(x: 655, y: 180, width: 190, height: 370)), with: .color(accent2.opacity(0.88)), lineWidth: 10)

        var axis = Path()
        axis.move(to: CGPoint(x: 250, y: 365))
        axis.addLine(to: CGPoint(x: 950, y: 365))
        context.stroke(axis, with: .color(.white.opacity(0.16)), style: StrokeStyle(lineWidth: 2, dash: [10, 12]))
    }

    private func drawCyber(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        var horizon = Path()
        horizon.move(to: CGPoint(x: 120, y: 560))
        horizon.addLine(to: CGPoint(x: 440, y: 240))
        horizon.addLine(to: CGPoint(x: 760, y: 240))
        horizon.addLine(to: CGPoint(x: 1080, y: 560))
        context.stroke(horizon, with: .color(accent1.opacity(0.65)), lineWidth: 5)

        let visor = Path(roundedRect: CGRect(x: 370, y: 290, width: 460, height: 170), cornerRadius: 18)
        context.fill(visor, with: .color(accent1.opacity(0.12)))
        context.stroke(visor, with: .color(accent2.opacity(0.78)), lineWidth: 3)

        var base = Path()
        base.move(to: CGPoint(x: 180, y: 620))
        base.addLine(to: CGPoint(x: 1020, y: 620))
        context.stroke(base, with: .color(accent1.opacity(0.32)), lineWidth: 3)
    }

    private func drawWisp(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        context.fill(Path(ellipseIn: CGRect(x: 360, y: 90, width: 480, height: 480)), with: .color(accent1.opacity(0.12)))
        context.fill(Path(ellipseIn: CGRect(x: 470, y: 200, width: 260, height: 260)), with: .color(accent1.opacity(0.22)))
        context.fill(Path(ellipseIn: CGRect(x: 554, y: 284, width: 92, height: 92)), with: .color(.white.opacity(0.92)))

        var arc = Path()
        arc.move(to: CGPoint(x: 220, y: 560))
        arc.addQuadCurve(to: CGPoint(x: 980, y: 560), control: CGPoint(x: 600, y: 410))
        context.stroke(arc, with: .color(accent2.opacity(0.50)), lineWidth: 4)
    }

    private func drawValley(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        context.fill(Path(ellipseIn: CGRect(x: 724, y: 114, width: 192, height: 192)), with: .color(accent1.opacity(0.75)))

        var hill1 = Path()
        hill1.move(to: CGPoint(x: 0, y: 540))
        hill1.addQuadCurve(to: CGPoint(x: 640, y: 490), control: CGPoint(x: 320, y: 390))
        hill1.addQuadCurve(to: CGPoint(x: 1200, y: 470), control: CGPoint(x: 960, y: 590))
        hill1.addLine(to: CGPoint(x: 1200, y: 750))
        hill1.addLine(to: CGPoint(x: 0, y: 750))
        hill1.closeSubpath()
        context.fill(hill1, with: .color(accent2.opacity(0.34)))

        var hill2 = Path()
        hill2.move(to: CGPoint(x: 0, y: 610))
        hill2.addQuadCurve(to: CGPoint(x: 780, y: 570), control: CGPoint(x: 380, y: 480))
        hill2.addQuadCurve(to: CGPoint(x: 1200, y: 540), control: CGPoint(x: 1020, y: 640))
        hill2.addLine(to: CGPoint(x: 1200, y: 750))
        hill2.addLine(to: CGPoint(x: 0, y: 750))
        hill2.closeSubpath()
        context.fill(hill2, with: .color(accent2.opacity(0.58)))
    }

    private func drawPrism(in context: inout GraphicsContext, accent1: Color, accent2: Color) {
        var outer = Path()
        outer.move(to: CGPoint(x: 600, y: 150))
        outer.addLine(to: CGPoint(x: 860, y: 600))
        outer.addLine(to: CGPoint(x: 340, y: 600))
        outer.closeSubpath()
        context.fill(outer, with: .color(accent1.opacity(0.14)))
        context.stroke(outer, with: .color(accent1.opacity(0.78)), lineWidth: 4)

        var inner = Path()
        inner.move(to: CGPoint(x: 600, y: 590))
        inner.addLine(to: CGPoint(x: 740, y: 340))
        inner.addLine(to: CGPoint(x: 460, y: 340))
        inner.closeSubpath()
        context.fill(inner, with: .color(accent2.opacity(0.65)))
    }
}
