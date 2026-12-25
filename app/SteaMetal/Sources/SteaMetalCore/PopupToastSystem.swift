import SwiftUI
import Observation

// MARK: - Locked Bottom-Right Popup Specification (Steam Navy #162A45 + Live 360-Degree Ring Timer)

/// Canonical design tokens for the locked Steam Navy bottom-right slide-in popup system.
/// Pure flat 2D solid-filled card in both Dark and Light modes: zero drop shadow, zero border, zero glass blur.
public enum SteamNavyPopupSpec {
    public static let surfaceHex: UInt32 = 0x162A45
    public static let warningAccentHex: UInt32 = 0xF26D78

    public static let surfaceFill = Color(hex: surfaceHex)
    public static let primaryInk = Color.white
    public static let secondaryInk = Color.white.opacity(0.62)
    public static let connectedStatusInk = Color.white.opacity(0.72)
    public static let warningAccent = Color(hex: warningAccentHex)
    public static let lowBatteryTextHex: UInt32 = 0xFF9BA3
    public static let lowBatteryTextInk = Color(hex: lowBatteryTextHex)
    public static let ringTrackStroke = Color.white.opacity(0.16)
    public static let actionPillFill = Color.white.opacity(0.13)
    public static let actionPillHoverFill = Color.white.opacity(0.22)
    public static let setupCTAFill = Color.white
    public static let setupCTAHoverFill = Color.white.opacity(0.90)
    public static let setupCTAInk = Color(hex: surfaceHex)
    public static let setupCTAHeight: CGFloat = 30.0
    public static let setupCTAHorizontalPadding: CGFloat = 14.0
    public static let dismissIconBaseOpacity: Double = 0.42

    public static let cardWidth: CGFloat = 334.0
    public static let minHorizontalMargin: CGFloat = 40.0
    public static let cardCornerRadius: CGFloat = 22.0
    public static let edgeInset: CGFloat = 24.0
    public static let stackSpacing: CGFloat = 10.0
    public static let maxLivePopups: Int = 3
    public static let defaultDuration: TimeInterval = 4.2
    public static let minResumeDuration: TimeInterval = 0.6

    public static let contentPadding = EdgeInsets(top: 13, leading: 13, bottom: 13, trailing: 15)
    public static let contentSpacing: CGFloat = 12.0

    public static let ringVesselSize: CGFloat = 38.0
    public static let ringDiameter: CGFloat = 33.0
    public static let ringStrokeWidth: CGFloat = 1.75

    public static let titleFontSize: CGFloat = 13.5
    public static let titleTracking: CGFloat = -0.24
    public static let subtitleFontSize: CGFloat = 12.0
    public static let actionFontSize: CGFloat = 11.5

    public static let enterOffsetX: CGFloat = 44.0
    public static let enterOffsetY: CGFloat = 6.0
    public static let enterScale: CGFloat = 0.985
    public static let exitOffsetX: CGFloat = 48.0
}

// MARK: - Extensible Popup Payload Model

public enum PopupToastKind: String, Sendable, Equatable, CaseIterable {
    case controller
    case sync
    case launch
    case store
    case warning
}

public struct PopupToastItem: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let kind: PopupToastKind
    public let title: String
    public let subtitle: String
    public let actionLabel: String?
    public let isWarning: Bool
    public let duration: TimeInterval
    /// Optional explicit progress fraction (`0...1`) overriding the live countdown drain.
    public let progress: Double?
    /// Optional Card 01 structured controller hardware payload (consumer-clean title, battery, transport symbol).
    public let controllerMetadata: ControllerToastMetadata?
    public var isPaused: Bool
    public var remainingDuration: TimeInterval
    public var resumedAt: Date?

    public init(
        id: UUID = UUID(),
        kind: PopupToastKind,
        title: String,
        subtitle: String,
        actionLabel: String? = nil,
        isWarning: Bool = false,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        controllerMetadata: ControllerToastMetadata? = nil,
        isPaused: Bool = false,
        remainingDuration: TimeInterval? = nil,
        resumedAt: Date? = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = controllerMetadata?.displayTitle ?? title
        self.subtitle = subtitle
        self.actionLabel = actionLabel
        self.isWarning = isWarning || (controllerMetadata?.isLowBattery ?? false)
        self.duration = max(0.1, duration)
        self.progress = progress
        self.controllerMetadata = controllerMetadata
        self.isPaused = isPaused
        self.remainingDuration = max(0, remainingDuration ?? max(0.1, duration))
        self.resumedAt = isPaused ? nil : resumedAt
    }

    /// Convenience initializer for locked Card 01 (`Controller`) popups with sanitized hardware metadata.
    public static func controllerConnected(
        controller: HardwareControllerKind,
        batteryPercent: Int? = nil,
        connection: ControllerConnectionType,
        separator: ControllerMetaSeparator = .besideTitle,
        actionLabel: String? = "Setup",
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = ControllerToastMetadata(
            controller: controller,
            batteryPercent: batteryPercent,
            connection: connection,
            separator: separator
        )
        return PopupToastItem(
            kind: .controller,
            title: meta.displayTitle,
            subtitle: meta.statusSubtitle,
            actionLabel: actionLabel,
            isWarning: meta.isLowBattery,
            duration: duration,
            progress: progress,
            controllerMetadata: meta,
            resumedAt: now
        )
    }

    public func currentRemainingFraction(at now: Date = Date()) -> Double {
        if let progress {
            return max(0.0, min(1.0, progress))
        }
        guard duration > 0 else { return 0.0 }
        if isPaused || resumedAt == nil {
            return max(0.0, min(1.0, remainingDuration / duration))
        }
        let elapsed = max(0.0, now.timeIntervalSince(resumedAt!))
        let remaining = max(0.0, remainingDuration - elapsed)
        return max(0.0, min(1.0, remaining / duration))
    }
}

// MARK: - Observable Popup Queue Coordinator (Max 3 Stacked, Hover-to-Pause)

@MainActor
@Observable
public final class PopupToastCenter {
    public private(set) var items: [PopupToastItem] = []
    public let maxVisible: Int
    public let autoScheduleTimers: Bool

    private var actions: [UUID: @MainActor () -> Void] = [:]
    private var dismissTasks: [UUID: Task<Void, Never>] = [:]

    public init(
        initialItems: [PopupToastItem] = [],
        maxVisible: Int = SteamNavyPopupSpec.maxLivePopups,
        autoScheduleTimers: Bool = true
    ) {
        self.maxVisible = max(1, maxVisible)
        self.autoScheduleTimers = autoScheduleTimers
        self.items = Array(initialItems.suffix(self.maxVisible))
    }

    @discardableResult
    public func enqueue(
        kind: PopupToastKind,
        title: String,
        subtitle: String,
        actionLabel: String? = nil,
        isWarning: Bool = false,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        controllerMetadata: ControllerToastMetadata? = nil,
        now: Date = Date(),
        onAction: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        // Evict oldest live popup(s) to keep stack strictly within maxVisible (3)
        while items.count >= maxVisible {
            if let oldest = items.first {
                removeImmediately(id: oldest.id)
            } else {
                break
            }
        }

        let item = PopupToastItem(
            kind: kind,
            title: title,
            subtitle: subtitle,
            actionLabel: actionLabel,
            isWarning: isWarning,
            duration: duration,
            progress: progress,
            controllerMetadata: controllerMetadata,
            isPaused: false,
            remainingDuration: duration,
            resumedAt: now
        )

        if let onAction {
            actions[item.id] = onAction
        }

        withAnimation(SteaMetalTheme.Motion.glide) {
            items.append(item)
        }

        if autoScheduleTimers && progress == nil {
            scheduleDismiss(for: item.id, after: item.remainingDuration)
        }

        return item
    }

    @discardableResult
    public func enqueueController(
        controller: HardwareControllerKind,
        batteryPercent: Int? = nil,
        connection: ControllerConnectionType,
        separator: ControllerMetaSeparator = .besideTitle,
        actionLabel: String? = "Setup",
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        now: Date = Date(),
        onAction: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let meta = ControllerToastMetadata(
            controller: controller,
            batteryPercent: batteryPercent,
            connection: connection,
            separator: separator
        )
        return enqueue(
            kind: .controller,
            title: meta.displayTitle,
            subtitle: meta.statusSubtitle,
            actionLabel: actionLabel,
            isWarning: meta.isLowBattery,
            duration: duration,
            progress: progress,
            controllerMetadata: meta,
            now: now,
            onAction: onAction
        )
    }

    public func dismiss(id: UUID) {
        dismissTasks[id]?.cancel()
        dismissTasks.removeValue(forKey: id)
        actions.removeValue(forKey: id)
        withAnimation(SteaMetalTheme.Motion.glide) {
            items.removeAll { $0.id == id }
        }
    }

    public func setPaused(_ paused: Bool, for id: UUID, now: Date = Date()) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]
        guard item.isPaused != paused else { return }

        if paused {
            dismissTasks[id]?.cancel()
            dismissTasks.removeValue(forKey: id)
            if let resumedAt = item.resumedAt {
                let elapsed = max(0, now.timeIntervalSince(resumedAt))
                item.remainingDuration = max(
                    SteamNavyPopupSpec.minResumeDuration,
                    item.remainingDuration - elapsed
                )
            }
            item.isPaused = true
            item.resumedAt = nil
            items[index] = item
        } else {
            item.isPaused = false
            item.resumedAt = now
            items[index] = item
            if autoScheduleTimers && item.progress == nil {
                scheduleDismiss(for: id, after: item.remainingDuration)
            }
        }
    }

    public func triggerAction(for id: UUID) {
        let callback = actions[id]
        dismiss(id: id)
        callback?()
    }

    public func clearAll() {
        for task in dismissTasks.values {
            task.cancel()
        }
        dismissTasks.removeAll()
        actions.removeAll()
        withAnimation(SteaMetalTheme.Motion.glide) {
            items.removeAll()
        }
    }

    private func removeImmediately(id: UUID) {
        dismissTasks[id]?.cancel()
        dismissTasks.removeValue(forKey: id)
        actions.removeValue(forKey: id)
        items.removeAll { $0.id == id }
    }

    private func scheduleDismiss(for id: UUID, after delay: TimeInterval) {
        dismissTasks[id]?.cancel()
        let nanos = UInt64(max(0.05, delay) * 1_000_000_000)
        dismissTasks[id] = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: nanos)
            guard let self, !Task.isCancelled else { return }
            self.dismiss(id: id)
        }
    }
}

// MARK: - Bottom-Right Slide-In Popup Overlay

/// Bottom-right overlay pinned 24pt from trailing and bottom edges.
/// Stacks up to 3 solid Steam Navy (`#162A45`) cards bottom-up with pure flat 2D styling.
public struct PopupToastOverlay: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let center: PopupToastCenter

    public init(center: PopupToastCenter) {
        self.center = center
    }

    public var body: some View {
        GeometryReader { proxy in
            let maxW = max(220, proxy.size.width - SteamNavyPopupSpec.minHorizontalMargin)
            let resolvedCardW = min(SteamNavyPopupSpec.cardWidth, maxW)

            VStack(alignment: .trailing, spacing: SteamNavyPopupSpec.stackSpacing) {
                ForEach(center.items) { item in
                    SteamNavyPopupCardView(
                        item: item,
                        cardWidth: resolvedCardW,
                        onHoverChanged: { hovering in
                            center.setPaused(hovering, for: item.id)
                        },
                        onAction: {
                            center.triggerAction(for: item.id)
                        },
                        onDismiss: {
                            center.dismiss(id: item.id)
                        }
                    )
                    .transition(Self.cardTransition)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            .padding(.trailing, SteamNavyPopupSpec.edgeInset)
            .padding(.bottom, SteamNavyPopupSpec.edgeInset)
            .animation(isSnapshot ? nil : SteaMetalTheme.Motion.glide, value: center.items.map(\.id))
        }
        .allowsHitTesting(!center.items.isEmpty)
    }

    private static var cardTransition: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: SlidePopupTransitionModifier(
                    offsetX: SteamNavyPopupSpec.enterOffsetX,
                    offsetY: SteamNavyPopupSpec.enterOffsetY,
                    scale: SteamNavyPopupSpec.enterScale,
                    opacity: 0
                ),
                identity: SlidePopupTransitionModifier(offsetX: 0, offsetY: 0, scale: 1, opacity: 1)
            ),
            removal: .modifier(
                active: SlidePopupTransitionModifier(
                    offsetX: SteamNavyPopupSpec.exitOffsetX,
                    offsetY: 0,
                    scale: 1,
                    opacity: 0
                ),
                identity: SlidePopupTransitionModifier(offsetX: 0, offsetY: 0, scale: 1, opacity: 1)
            )
        )
    }
}

private struct SlidePopupTransitionModifier: ViewModifier {
    let offsetX: CGFloat
    let offsetY: CGFloat
    let scale: CGFloat
    let opacity: Double

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .offset(x: offsetX, y: offsetY)
            .opacity(opacity)
    }
}

// MARK: - Solid Steam Navy Card + Live 360-Degree Ring Timer

public struct SteamNavyPopupCardView: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot

    public let item: PopupToastItem
    public let cardWidth: CGFloat
    public let onHoverChanged: (Bool) -> Void
    public let onAction: () -> Void
    public let onDismiss: () -> Void

    @State private var isActionHovered = false
    @State private var isDismissHovered = false

    public init(
        item: PopupToastItem,
        cardWidth: CGFloat = SteamNavyPopupSpec.cardWidth,
        onHoverChanged: @escaping (Bool) -> Void = { _ in },
        onAction: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void = {}
    ) {
        self.item = item
        self.cardWidth = cardWidth
        self.onHoverChanged = onHoverChanged
        self.onAction = onAction
        self.onDismiss = onDismiss
    }

    private var ringStrokeColor: Color {
        item.isWarning ? SteamNavyPopupSpec.warningAccent : SteamNavyPopupSpec.primaryInk
    }

    private var glyphColor: Color {
        if item.controllerMetadata != nil {
            return SteamNavyPopupSpec.primaryInk
        }
        return item.isWarning ? SteamNavyPopupSpec.warningAccent : SteamNavyPopupSpec.primaryInk
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SteamNavyPopupSpec.cardCornerRadius, style: .continuous)

        HStack(spacing: SteamNavyPopupSpec.contentSpacing) {
            ringTimerVessel

            if let meta = item.controllerMetadata {
                controllerCopyColumn(meta)
            } else {
                standardCopyColumn
            }

            trailingControl
        }
        .padding(SteamNavyPopupSpec.contentPadding)
        .frame(width: cardWidth)
        .background(shape.fill(SteamNavyPopupSpec.surfaceFill))
        .clipShape(shape)
        .contentShape(shape)
        .onTapGesture {
            onDismiss()
        }
        .onHover { hovering in
            guard !isSnapshot else { return }
            onHoverChanged(hovering)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(item.title), \(item.subtitle)")
    }

    private var standardCopyColumn: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.title)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(item.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(SteamNavyPopupSpec.secondaryInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func controllerCopyColumn(_ meta: ControllerToastMetadata) -> some View {
        let percentInk = meta.isLowBattery
            ? SteamNavyPopupSpec.lowBatteryTextInk
            : SteamNavyPopupSpec.secondaryInk

        return VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(meta.displayTitle)
                    .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                    .tracking(SteamNavyPopupSpec.titleTracking)
                    .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                    .lineLimit(1)

                if meta.separator == .besideTitle {
                    ConnectionSymbolView(
                        connection: meta.connection,
                        scale: 0.88,
                        strokeOpacity: meta.connection == .bluetooth ? 0.72 : 0.78
                    )
                }
            }

            controllerMetadataRow(meta, percentInk: percentInk)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func controllerMetadataRow(_ meta: ControllerToastMetadata, percentInk: Color) -> some View {
        // USB-C wired: zero battery bar, zero percentage, zero charging bolt -> crisp "Connected" only
        if meta.isWired {
            let wiredStatus = Text("Connected")
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.connectedStatusInk)
                .lineLimit(1)

            switch meta.separator {
            case .besideTitle:
                wiredStatus
            case .transportChip:
                HStack(spacing: 8) {
                    ConnectionSymbolView(connection: .usbC, scale: 0.84)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.12)))
                    wiredStatus
                }
            default:
                HStack(spacing: 8) {
                    ConnectionSymbolView(connection: .usbC)
                    wiredStatus
                }
            }
        } else if let pct = meta.batteryPercent {
            let batteryGroup = HStack(spacing: 5) {
                BatteryGlyphView(percent: pct, isCharging: false)
                Text("\(pct)%")
                    .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(percentInk)
            }

            switch meta.separator {
            case .besideTitle:
                batteryGroup
            case .cleanBreath:
                HStack(spacing: 10) {
                    batteryGroup
                    ConnectionSymbolView(connection: meta.connection)
                }
            case .hairlineTick:
                HStack(spacing: 8) {
                    batteryGroup
                    Capsule()
                        .fill(Color.white.opacity(0.24))
                        .frame(width: 1, height: 10)
                    ConnectionSymbolView(connection: meta.connection)
                }
            case .transportChip:
                HStack(spacing: 8) {
                    batteryGroup
                    ConnectionSymbolView(connection: meta.connection, scale: 0.90)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Color.white.opacity(0.11)))
                }
            case .microSlash:
                HStack(spacing: 7) {
                    batteryGroup
                    PopupMicroSlashGlyph()
                        .stroke(
                            Color.white.opacity(0.28),
                            style: StrokeStyle(lineWidth: 1.15, lineCap: .round)
                        )
                        .frame(width: 6, height: 10)
                    ConnectionSymbolView(connection: meta.connection)
                }
            case .symbolFirst:
                HStack(spacing: 9) {
                    ConnectionSymbolView(connection: meta.connection)
                    batteryGroup
                }
            }
        } else {
            Text("Connected")
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.connectedStatusInk)
                .lineLimit(1)
        }
    }

    // MARK: - Leading 38x38 Live 360-Degree Ring Timer

    @ViewBuilder
    private var ringTimerVessel: some View {
        if !isSnapshot && !item.isPaused && item.progress == nil {
            TimelineView(.animation) { timeline in
                ringVesselBody(fraction: item.currentRemainingFraction(at: timeline.date))
            }
        } else {
            ringVesselBody(fraction: item.currentRemainingFraction())
        }
    }

    private func ringVesselBody(fraction: Double) -> some View {
        ZStack {
            // 33pt track ring (r = 16.5pt, 1.75pt stroke)
            Circle()
                .stroke(
                    SteamNavyPopupSpec.ringTrackStroke,
                    lineWidth: SteamNavyPopupSpec.ringStrokeWidth
                )
                .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)

            // Active 360-degree draining arc starting cleanly at 12 o'clock (-90 deg)
            Circle()
                .trim(from: 0, to: CGFloat(fraction))
                .stroke(
                    ringStrokeColor,
                    style: StrokeStyle(
                        lineWidth: SteamNavyPopupSpec.ringStrokeWidth,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))
                .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)

            popupKindGlyph
                .foregroundStyle(glyphColor)
        }
        .frame(width: SteamNavyPopupSpec.ringVesselSize, height: SteamNavyPopupSpec.ringVesselSize)
    }

    @ViewBuilder
    private var popupKindGlyph: some View {
        switch item.kind {
        case .controller:
            if let meta = item.controllerMetadata {
                HardwareControllerIconView(kind: meta.controller, baseWidth: 23.0)
                    .foregroundStyle(SteamNavyPopupSpec.primaryInk)
            } else {
                BootstrapControllerIconView(size: 16)
            }
        case .sync:
            PopupCheckGlyph()
                .stroke(
                    glyphColor,
                    style: StrokeStyle(lineWidth: 2.1, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 15, height: 15)
        case .launch:
            PopupPlayGlyph()
                .fill(glyphColor)
                .frame(width: 13, height: 13)
        case .store:
            PopupPlusGlyph()
                .stroke(
                    glyphColor,
                    style: StrokeStyle(lineWidth: 2.0, lineCap: .round)
                )
                .frame(width: 15, height: 15)
        case .warning:
            PopupAlertGlyph()
                .frame(width: 15, height: 15)
        }
    }

    // MARK: - Right Slot: Crisp Solid White Setup CTA (Card 01) / Action Pill / Subtle Dismiss X

    @ViewBuilder
    private var trailingControl: some View {
        if let actionLabel = item.actionLabel, !actionLabel.isEmpty {
            let isSolidWhiteCTA = item.controllerMetadata != nil
            Button(action: onAction) {
                Text(actionLabel)
                    .font(.system(size: SteamNavyPopupSpec.actionFontSize, weight: .semibold))
                    .foregroundStyle(
                        isSolidWhiteCTA
                            ? SteamNavyPopupSpec.setupCTAInk
                            : SteamNavyPopupSpec.primaryInk
                    )
                    .padding(.horizontal, isSolidWhiteCTA ? SteamNavyPopupSpec.setupCTAHorizontalPadding : 12)
                    .frame(height: isSolidWhiteCTA ? SteamNavyPopupSpec.setupCTAHeight : nil)
                    .padding(.vertical, isSolidWhiteCTA ? 0 : 6)
                    .background(
                        Capsule()
                            .fill(
                                isSolidWhiteCTA
                                    ? (isActionHovered ? SteamNavyPopupSpec.setupCTAHoverFill : SteamNavyPopupSpec.setupCTAFill)
                                    : (isActionHovered ? SteamNavyPopupSpec.actionPillHoverFill : SteamNavyPopupSpec.actionPillFill)
                            )
                    )
            }
            .buttonStyle(FlatTactileButtonStyle(pressedScale: 0.94))
            .onHover { hovering in
                guard !isSnapshot else { return }
                withAnimation(.easeInOut(duration: 0.18)) {
                    isActionHovered = hovering
                }
            }
        } else {
            Button(action: onDismiss) {
                PopupDismissXGlyph()
                    .stroke(
                        SteamNavyPopupSpec.primaryInk,
                        style: StrokeStyle(lineWidth: 2.1, lineCap: .round)
                    )
                    .frame(width: 11, height: 11)
                    .frame(width: 24, height: 24)
                    .opacity(isDismissHovered ? 1.0 : SteamNavyPopupSpec.dismissIconBaseOpacity)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { hovering in
                guard !isSnapshot else { return }
                withAnimation(.easeInOut(duration: 0.18)) {
                    isDismissHovered = hovering
                }
            }
            .accessibilityLabel("Dismiss")
        }
    }
}

// MARK: - Crisp Native Popup Vector Glyphs

private struct PopupCheckGlyph: Shape {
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

private struct PopupPlayGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 7.5 * sx, y: 4.8 * sy))
        path.addLine(to: CGPoint(x: 19.5 * sx, y: 12.0 * sy))
        path.addLine(to: CGPoint(x: 7.5 * sx, y: 19.2 * sy))
        path.closeSubpath()
        return path
    }
}

private struct PopupPlusGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        var path = Path()
        path.move(to: CGPoint(x: 12.0 * sx, y: 5.0 * sy))
        path.addLine(to: CGPoint(x: 12.0 * sx, y: 19.0 * sy))
        path.move(to: CGPoint(x: 5.0 * sx, y: 12.0 * sy))
        path.addLine(to: CGPoint(x: 19.0 * sx, y: 12.0 * sy))
        return path
    }
}

private struct PopupAlertGlyph: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 24.0
            let sy = size.height / 24.0
            let unit = min(sx, sy)

            context.stroke(
                Path(ellipseIn: CGRect(x: 3.5 * sx, y: 3.5 * sy, width: 17.0 * sx, height: 17.0 * sy)),
                with: .foreground,
                lineWidth: 1.8 * unit
            )
            var stem = Path()
            stem.move(to: CGPoint(x: 12.0 * sx, y: 8.2 * sy))
            stem.addLine(to: CGPoint(x: 12.0 * sx, y: 12.5 * sy))
            context.stroke(
                stem,
                with: .foreground,
                style: StrokeStyle(lineWidth: 1.9 * unit, lineCap: .round)
            )
            context.fill(
                Path(ellipseIn: CGRect(x: 10.95 * sx, y: 14.75 * sy, width: 2.1 * sx, height: 2.1 * sy)),
                with: .foreground
            )
        }
    }
}

private struct PopupDismissXGlyph: Shape {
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

private struct PopupMicroSlashGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + rect.width * 0.80, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.20, y: rect.maxY))
        return path
    }
}
