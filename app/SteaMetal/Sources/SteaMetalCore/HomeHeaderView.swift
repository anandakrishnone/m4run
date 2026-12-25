import SwiftUI

// MARK: - Locked Element 03: Open Editorial Top Header Bar

public enum HomeNavTab: String, CaseIterable, Sendable, Identifiable {
    case library = "Library"
    case performance = "Performance"
    case system = "System"

    public var id: String { rawValue }
}

/// Locked Open Editorial Home Header (`Left Back` flow + `Bootstrap Sculpt` Icon Circle):
/// - Strict 3-column symmetric layout so center editorial nav is dead-center at `x = 50%`
/// - Left: Pure round `36x36` locked `1.07x` BrandIconView + `"SteaMetal"` (`15pt` semibold)
/// - Center: Borderless typography nav (`Library`, `Performance`, `System`) with `2pt` sliding underline
/// - Right: Clean `HStack(spacing: 8)` holding the locked `36x36` Controller `Icon Circle`
///   (`Bootstrap Sculpt` at `21.25pt`) directly left of `[All Games]`, which collapses cleanly
///   inside All Games leaving the Controller circle calmly right-aligned
public struct HomeHeaderView: View {
    @Environment(\.steametalTheme) private var theme
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    @Binding public var activeTab: HomeNavTab
    public let isAllGamesOpen: Bool
    public let isControllersPanelOpen: Bool
    public let gameCount: Int
    public let onSelectLibraryCarousel: () -> Void
    public let onToggleControllers: () -> Void
    public let onOpenAllGames: () -> Void

    @State private var brandAssemblyOffset: CGFloat = 0
    @Namespace private var navUnderlineNamespace

    public init(
        activeTab: Binding<HomeNavTab>,
        isAllGamesOpen: Bool,
        isControllersPanelOpen: Bool = false,
        gameCount: Int = 1,
        onSelectLibraryCarousel: @escaping () -> Void,
        onToggleControllers: @escaping () -> Void = {},
        onOpenAllGames: @escaping () -> Void
    ) {
        self._activeTab = activeTab
        self.isAllGamesOpen = isAllGamesOpen
        self.isControllersPanelOpen = isControllersPanelOpen
        self.gameCount = gameCount
        self.onSelectLibraryCarousel = onSelectLibraryCarousel
        self.onToggleControllers = onToggleControllers
        self.onOpenAllGames = onOpenAllGames
    }

    public var body: some View {
        ZStack {
            // Left & Right columns aligned to opposite outer edges
            HStack(spacing: 16) {
                brandButton
                Spacer(minLength: 16)
                rightActionsCluster
            }

            // Center column mathematically dead-center at x = 50%
            editorialNav
        }
        .frame(height: 44)
    }

    // MARK: - Left: Brand Identity

    private var brandButton: some View {
        Button(action: triggerBrandAssembly) {
            HStack(spacing: 12) {
                BrandIconView(size: 36, assemblyOffset: brandAssemblyOffset)
                Text("SteaMetal")
                    .font(.system(size: 15, weight: .semibold))
                    .tracking(-0.30)
                    .foregroundStyle(theme.primaryInk)
            }
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.97))
    }

    // MARK: - Center: Borderless Open Editorial Nav + Sliding 2pt Hairline Underline

    private var editorialNav: some View {
        HStack(spacing: 28) {
            ForEach(HomeNavTab.allCases) { tab in
                let isSelected = activeTab == tab
                Button {
                    if isSnapshot {
                        activeTab = tab
                    } else {
                        withAnimation(SteaMetalTheme.Motion.glide) {
                            activeTab = tab
                        }
                    }
                    if tab == .library && isAllGamesOpen {
                        onSelectLibraryCarousel()
                    }
                } label: {
                    VStack(spacing: 5) {
                        Text(tab.rawValue)
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(theme.primaryInk.opacity(isSelected ? 1.0 : 0.56))
                            .padding(.top, 4)

                        ZStack {
                            Capsule()
                                .fill(Color.clear)
                                .frame(height: 2)

                            if isSelected {
                                Capsule()
                                    .fill(theme.primaryInk)
                                    .frame(height: 2)
                                    .matchedGeometryEffect(id: "editorialNavUnderline", in: navUnderlineNamespace)
                            }
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Right: Locked Controller Icon Circle + Single All Games Pill

    private var rightActionsCluster: some View {
        let showAllGames = CarouselLayoutEngine.shouldShowAllGamesButton(
            isAllGamesOpen: isAllGamesOpen,
            gameCount: gameCount
        )

        return HStack(spacing: 8) {
            controllerIconCircleButton

            if showAllGames {
                Button(action: onOpenAllGames) {
                    HStack(spacing: 7) {
                        HeaderAllGamesGlyph()
                            .frame(width: 13.5, height: 13.5)
                        Text("All Games")
                            .font(.system(size: 12.5, weight: .medium))
                    }
                    .foregroundStyle(theme.primaryInk)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(
                        Capsule()
                            .fill(theme.pillSurfaceFill)
                            .overlay(
                                Capsule()
                                    .strokeBorder(theme.pillSurfaceBorder, lineWidth: 1)
                            )
                    )
                }
                .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.95))
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .help("Open All Games (/)")
            }
        }
        .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: showAllGames)
    }

    private var controllerIconCircleButton: some View {
        Button(action: onToggleControllers) {
            BootstrapControllerIconView(size: BootstrapControllerIconGeometry.lockedHeaderIconSize)
                .foregroundStyle(isControllersPanelOpen ? theme.heroIconActiveInk : theme.primaryInk)
                .frame(width: 36, height: 36)
                .background(
                    Circle()
                        .fill(isControllersPanelOpen ? theme.heroIconActiveFill : theme.pillSurfaceFill)
                        .overlay(
                            Circle()
                                .strokeBorder(theme.pillSurfaceBorder, lineWidth: 1)
                        )
                )
        }
        .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.94))
        .accessibilityLabel("Controllers")
        .accessibilityValue(isControllersPanelOpen ? "Open" : "Closed")
        .help("Controllers (C)")
    }

    private func triggerBrandAssembly() {
        guard !isSnapshot else { return }
        withAnimation(SteaMetalTheme.Motion.tactile) {
            brandAssemblyOffset = 1.0
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(260))
            withAnimation(SteaMetalTheme.Motion.assembly) {
                brandAssemblyOffset = 0.0
            }
        }
    }
}

// MARK: - Crisp All Games Grid-Search Glyph

private struct HeaderAllGamesGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let strokeW = 1.75 * min(sx, sy)

            context.stroke(
                Path(roundedRect: CGRect(x: 3.0 * sx, y: 3.0 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2.0 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(roundedRect: CGRect(x: 13.8 * sx, y: 3.0 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2.0 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(roundedRect: CGRect(x: 3.0 * sx, y: 13.8 * sy, width: 7.2 * sx, height: 7.2 * sy), cornerRadius: 2.0 * sx),
                with: .foreground,
                lineWidth: strokeW
            )
            context.stroke(
                Path(ellipseIn: CGRect(x: 14.0 * sx, y: 14.0 * sy, width: 6.4 * sx, height: 6.4 * sy)),
                with: .foreground,
                lineWidth: strokeW
            )
            var handle = Path()
            handle.move(to: CGPoint(x: 19.8 * sx, y: 19.8 * sy))
            handle.addLine(to: CGPoint(x: 21.5 * sx, y: 21.5 * sy))
            context.stroke(
                handle,
                with: .foreground,
                style: StrokeStyle(lineWidth: strokeW, lineCap: .round)
            )
        }
    }
}
