import SwiftUI

// MARK: - Locked All Games Scrollable & Searchable Library View (Left Back Flow)

/// Scrollable & searchable All Games library view paired with the locked `Left Back` flow:
/// - Left toolbar: pure flat `[< Back]` 40pt pill right beside instant Search pill (`Search N Steam games...`)
/// - Right toolbar: flat segmented filter (`All` | `Installed` | `Cloud`) + quiet tabular game count
/// - Responsive 4-column scrollable grid of 16:10 rounded-22 cover cards with bottom scrim & hover/selected CTA
public struct AllGamesLibraryView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let games: [GameLibraryItem]
    public let activeGameIndex: Int
    @Binding public var filter: GameLibraryFilter
    @Binding public var searchQuery: String
    public let onBack: () -> Void
    public let onPickGame: (Int) -> Void

    @FocusState private var isSearchFocused: Bool
    @State private var hoveredGameID: String?

    public init(
        games: [GameLibraryItem],
        activeGameIndex: Int,
        filter: Binding<GameLibraryFilter>,
        searchQuery: Binding<String>,
        onBack: @escaping () -> Void,
        onPickGame: @escaping (Int) -> Void
    ) {
        self.games = games
        self.activeGameIndex = activeGameIndex
        self._filter = filter
        self._searchQuery = searchQuery
        self.onBack = onBack
        self.onPickGame = onPickGame
    }

    private var filteredGames: [IndexedGameLibraryItem] {
        GameLibrarySearchEngine.filter(games: games, filter: filter, query: searchQuery)
    }

    public var body: some View {
        GeometryReader { proxy in
            let colCount = Self.columnCount(for: proxy.size.width)
            let columns = Array(
                repeating: GridItem(.flexible(minimum: 150), spacing: 16),
                count: colCount
            )

            VStack(spacing: 0) {
                toolbar
                    .padding(.bottom, 20)

                if filteredGames.isEmpty {
                    emptyState
                } else if isSnapshot {
                    snapshotGrid(colCount: colCount)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        .clipped()
                } else {
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVGrid(columns: columns, spacing: 16) {
                            ForEach(filteredGames) { entry in
                                cardView(for: entry)
                            }
                        }
                        .padding(.bottom, 24)
                    }
                }
            }
        }
    }

    private func cardView(for entry: IndexedGameLibraryItem) -> some View {
        AllGamesLibraryCard(
            game: entry.game,
            isSelected: entry.index == activeGameIndex,
            isHovered: hoveredGameID == entry.id,
            onSelect: { onPickGame(entry.index) }
        )
        .onHover { hovering in
            guard !isSnapshot else { return }
            withAnimation(SteaMetalTheme.Motion.glide) {
                if hovering {
                    hoveredGameID = entry.id
                } else if hoveredGameID == entry.id {
                    hoveredGameID = nil
                }
            }
        }
    }

    private func snapshotGrid(colCount: Int) -> some View {
        let rows = stride(from: 0, to: filteredGames.count, by: colCount).map { start in
            Array(filteredGames[start..<min(start + colCount, filteredGames.count)])
        }
        return VStack(spacing: 16) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 16) {
                    ForEach(row) { entry in
                        cardView(for: entry)
                            .frame(maxWidth: .infinity)
                    }
                    if row.count < colCount {
                        ForEach(0..<(colCount - row.count), id: \.self) { _ in
                            Color.clear
                                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
            }
        }
        .padding(.bottom, 24)
    }

    public nonisolated static func columnCount(for width: CGFloat) -> Int {
        if width >= 920 { return 4 }
        if width >= 620 { return 3 }
        return 2
    }

    // MARK: - Top Toolbar (Left Back + Instant Search | Filter Pills + Live Count)

    private var toolbar: some View {
        HStack(spacing: 16) {
            HStack(spacing: 10) {
                backPillButton
                searchPillField
            }

            Spacer(minLength: 16)

            HStack(spacing: 10) {
                filterPillGroup

                Text(GameLibrarySearchEngine.countLabel(for: filteredGames.count))
                    .font(.system(size: 12, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(theme.mutedInk)
                    .padding(.leading, 4)
            }
        }
    }

    private var backPillButton: some View {
        Button(action: onBack) {
            HStack(spacing: 6) {
                LibraryBackChevronGlyph()
                    .stroke(
                        theme.primaryInk,
                        style: StrokeStyle(lineWidth: 1.95, lineCap: .round, lineJoin: .round)
                    )
                    .frame(width: 14, height: 14)
                Text("Back")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(theme.primaryInk)
            }
            .padding(.horizontal, 14)
            .frame(height: 40)
            .background(
                Capsule()
                    .fill(theme.pillSurfaceFill)
                    .overlay(
                        Capsule()
                            .strokeBorder(theme.pillSurfaceBorder, lineWidth: 1)
                    )
            )
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
        .accessibilityLabel("Back to Carousel")
        .help("Back to Carousel (Esc)")
    }

    private var searchPillField: some View {
        HStack(spacing: 10) {
            LibrarySearchMagnifierGlyph()
                .frame(width: 15, height: 15)
                .foregroundStyle(theme.primaryInk.opacity(0.60))

            let placeholder = GameLibrarySearchEngine.searchPlaceholder(for: games.count)

            ZStack(alignment: .leading) {
                if isSnapshot {
                    Text(searchQuery.isEmpty ? placeholder : searchQuery)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(searchQuery.isEmpty ? theme.placeholderInk : theme.primaryInk)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    if searchQuery.isEmpty {
                        Text(placeholder)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(theme.placeholderInk)
                            .allowsHitTesting(false)
                    }

                    TextField("", text: $searchQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(theme.primaryInk)
                        .focused($isSearchFocused)
                }
            }

            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                    isSearchFocused = true
                } label: {
                    LibraryClearXGlyph()
                        .stroke(
                            theme.primaryInk.opacity(0.65),
                            style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                        )
                        .frame(width: 11, height: 11)
                        .frame(width: 20, height: 20)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal, 16)
        .frame(width: 320, height: 40)
        .background(
            Capsule()
                .fill(theme.searchFieldFill(isFocused: isSearchFocused))
                .overlay(
                    Capsule()
                        .strokeBorder(theme.searchFieldBorder(isFocused: isSearchFocused), lineWidth: 1)
                )
        )
    }

    private var filterPillGroup: some View {
        HStack(spacing: 2) {
            ForEach(GameLibraryFilter.allCases) { option in
                let isSelected = filter == option
                Button {
                    if isSnapshot {
                        filter = option
                    } else {
                        withAnimation(SteaMetalTheme.Motion.glide) {
                            filter = option
                        }
                    }
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(isSelected ? theme.filterToggleActiveInk : theme.mutedInk)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(isSelected ? theme.filterToggleActiveFill : Color.clear)
                        )
                }
                .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.96))
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(theme.pillSurfaceFill)
                .overlay(
                    Capsule()
                        .strokeBorder(theme.pillSurfaceBorder, lineWidth: 1)
                )
        )
    }

    // MARK: - Empty Search State

    private var emptyState: some View {
        let copy = GameLibrarySearchEngine.emptyStateCopy(filter: filter, query: searchQuery)

        return VStack(spacing: 12) {
            Text(copy.message)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(theme.mutedInk)

            if let buttonTitle = copy.resetButtonTitle {
                Button {
                    if !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        searchQuery = ""
                        isSearchFocused = true
                    } else {
                        filter = .all
                    }
                } label: {
                    Text(buttonTitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(theme.primaryInk)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(theme.softActionFill))
                }
                .buttonStyle(FlatTactileButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 80)
    }
}

// MARK: - Individual 16:10 Rounded-22 All Games Grid Card

private struct AllGamesLibraryCard: View {
    @Environment(\.steametalTheme) private var theme

    let game: GameLibraryItem
    let isSelected: Bool
    let isHovered: Bool
    let onSelect: () -> Void

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
    }

    var body: some View {
        let showCTA = isSelected || isHovered

        Button(action: onSelect) {
            ZStack(alignment: .bottom) {
                GameCoverArtView(game: game)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Dark readable scrim matching from-black/90 via-black/28 to-black/10
                LinearGradient(
                    stops: [
                        .init(color: Color.black.opacity(0.10), location: 0.0),
                        .init(color: Color.black.opacity(0.28), location: 0.48),
                        .init(color: Color.black.opacity(0.90), location: 1.0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                HStack(alignment: .bottom, spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(game.gridEyebrowLine)
                            .font(.system(size: 11, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(Color.white.opacity(0.65))
                            .lineLimit(1)

                        Text(game.title)
                            .font(.system(size: 15, weight: .semibold))
                            .tracking(-0.30)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(game.primaryActionLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(game.installed ? Color(hex: 0x0B0D11) : Color.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(game.installed ? Color.white : Color.white.opacity(0.18))
                        )
                        .opacity(showCTA ? 1 : 0)
                        .offset(y: showCTA ? 0 : 6)
                }
                .padding(16)
            }
            .aspectRatio(16.0 / 10.0, contentMode: .fit)
            .clipShape(cardShape)
            .overlay(
                cardShape
                    .strokeBorder(
                        isSelected ? theme.libraryCardSelectedBorder : Color.clear,
                        lineWidth: 2
                    )
            )
            .offset(y: isHovered ? -3 : 0)
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.975))
        .accessibilityLabel("\(game.title), \(game.gridEyebrowLine)")
    }
}

// MARK: - Crisp Native Toolbar Vector Glyphs

private struct LibraryBackChevronGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 14.5 * sx, y: 6.0 * sy))
        path.addLine(to: CGPoint(x: 8.5 * sx, y: 12.0 * sy))
        path.addLine(to: CGPoint(x: 14.5 * sx, y: 18.0 * sy))
        return path
    }
}

private struct LibrarySearchMagnifierGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let lineWidth = 1.8 * min(sx, sy)

            context.stroke(
                Path(ellipseIn: CGRect(x: 4.0 * sx, y: 4.0 * sy, width: 14.0 * sx, height: 14.0 * sy)),
                with: .foreground,
                lineWidth: lineWidth
            )
            var stem = Path()
            stem.move(to: CGPoint(x: 16.5 * sx, y: 16.5 * sy))
            stem.addLine(to: CGPoint(x: 21.0 * sx, y: 21.0 * sy))
            context.stroke(
                stem,
                with: .foreground,
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
            )
        }
    }
}

private struct LibraryClearXGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 6.0 * sx, y: 6.0 * sy))
        path.addLine(to: CGPoint(x: 18.0 * sx, y: 18.0 * sy))
        path.move(to: CGPoint(x: 18.0 * sx, y: 6.0 * sy))
        path.addLine(to: CGPoint(x: 6.0 * sx, y: 18.0 * sy))
        return path
    }
}
