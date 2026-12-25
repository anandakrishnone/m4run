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

    // Locked Card 02 (Progress & Shaders) Artwork Ring tokens
    public static let progressArtBackdropHex: UInt32 = 0x0D1A2D
    public static let progressArtBackdrop = Color(hex: progressArtBackdropHex)
    public static let progressArtworkDiameter: CGFloat = 26.0
    public static let progressBrandDiameter: CGFloat = 24.0
    public static let progressArtActiveOpacity: Double = 0.95
    public static let progressArtCompleteOpacity: Double = 0.35
    public static let progressCheckSize: CGFloat = 16.0
    public static let progressCheckStrokeWidth: CGFloat = 2.15
    public static let progressPercentFontSize: CGFloat = 12.5
    public static let progressPercentTrailingPadding: CGFloat = 4.0
    public static let progressSubjectInk = Color.white.opacity(0.72)

    // Locked Card 03 (Game Launch - Coral Stop) Artwork Sweep tokens
    public static let launchOrbitArcFraction: Double = 0.33
    public static let launchOrbitDuration: TimeInterval = 1.35
    public static let coralStopFillOpacity: Double = 0.18
    public static let coralStopHoverOpacity: Double = 0.28
    public static let coralStopInkHex: UInt32 = 0xFF9BA3
    public static let coralStopFill = Color(hex: warningAccentHex, opacity: coralStopFillOpacity)
    public static let coralStopHoverFill = Color(hex: warningAccentHex, opacity: coralStopHoverOpacity)
    public static let coralStopInk = Color(hex: coralStopInkHex)
    public static let launchCTAHeight: CGFloat = 30.0
    public static let launchCTAHorizontalPadding: CGFloat = 14.0

    // Locked Card 04 (Library Synced - Steam Crest + Quiet X) tokens
    public static let syncCrestSize: CGFloat = 20.0
    public static let syncDismissBaseOpacity: Double = 0.56
    public static let syncDismissHoverFill = Color.white.opacity(0.12)

    // Locked Card 05 (Battery Low - Coral Controller) tokens
    public static let batteryLowDuration: TimeInterval = 4.8
    public static let batteryLowMinPercent: Int = 1
    public static let batteryLowMaxPercent: Int = 19
    public static let batteryCriticalThreshold: Int = 5

    // Locked Card 06 (Steam Offline - Solid Cut + Soft Retry) tokens
    public static let offlineDuration: TimeInterval = 5.2
    public static let offlineCloudSize: CGFloat = 21.5
    public static let softRetryFillOpacity: Double = 0.13
    public static let softRetryHoverOpacity: Double = 0.21
    public static let softRetryFill = Color.white.opacity(softRetryFillOpacity)
    public static let softRetryHoverFill = Color.white.opacity(softRetryHoverOpacity)
    public static let softRetryCTAHeight: CGFloat = 30.0
    public static let softRetryCTAHorizontalPadding: CGFloat = 14.0

    // Locked Card 07 (Launch Failed - Art Coral Ring + Soft Retry) tokens
    public static let launchFailedDuration: TimeInterval = 5.2

    // Locked Card 08 (Sign in Again - Steam Coral + Soft Sign in) tokens
    public static let sessionExpiredDuration: TimeInterval = 5.6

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
    case progress
    case sync
    case launch
    case store
    case warning
}

// MARK: - Locked Card 02: Progress & Shaders Metadata

public enum ProgressToastTask: String, Sendable, Equatable, CaseIterable, Identifiable {
    case shaders
    case install
    case update

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .shaders: return "Shaders"
        case .install: return "Install"
        case .update: return "Update"
        }
    }

    public var activeTitle: String {
        switch self {
        case .shaders: return "Preparing shaders"
        case .install: return "Installing"
        case .update: return "Updating SteaMetal"
        }
    }

    public var doneTitle: String {
        switch self {
        case .shaders: return "Shaders ready"
        case .install: return "Installed"
        case .update: return "Up to date"
        }
    }

    public var doneAction: String {
        switch self {
        case .shaders, .install: return "Play"
        case .update: return "Restart"
        }
    }
}

public struct ProgressToastMetadata: Sendable, Equatable {
    public let task: ProgressToastTask
    public let subject: String
    public let progress: Double
    public let gameCover: GameCoverSpec?
    public let localArtworkURL: URL?

    public init(
        task: ProgressToastTask,
        subject: String,
        progress: Double,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil
    ) {
        self.task = task
        self.subject = Self.sanitizeSubject(subject)
        self.progress = progress.isFinite ? max(0.0, min(1.0, progress)) : 0.0
        if task == .update {
            self.gameCover = nil
            self.localArtworkURL = nil
        } else {
            self.gameCover = gameCover
            self.localArtworkURL = localArtworkURL
        }
    }

    public init(
        task: ProgressToastTask,
        game: GameLibraryItem,
        progress: Double
    ) {
        self.init(
            task: task,
            subject: game.title,
            progress: progress,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL
        )
    }

    public var isComplete: Bool {
        progress >= 1.0
    }

    public var percentText: String {
        if isComplete {
            return "100%"
        }
        let rounded = min(99, max(0, Int((progress * 100.0).rounded())))
        return "\(rounded)%"
    }

    public var displayTitle: String {
        isComplete ? task.doneTitle : task.activeTitle
    }

    public var doneActionLabel: String {
        task.doneAction
    }

    public var usesGameArtwork: Bool {
        task != .update && gameCover != nil
    }

    /// Strips middots and trailing telemetry fragments so Card 02 copy stays purely consumer-clean.
    public static func sanitizeSubject(_ raw: String) -> String {
        let primary = raw.split(separator: "·", maxSplits: 1, omittingEmptySubsequences: false).first
            .map(String.init) ?? raw
        return primary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Locked Card 03: Game Launch (Coral Stop + Artwork Sweep) Metadata

public enum LaunchPhase: String, Sendable, Equatable, CaseIterable {
    case starting
    case running

    public var subtitle: String {
        switch self {
        case .starting: return "Starting game"
        case .running: return "Now playing"
        }
    }
}

public struct LaunchToastMetadata: Sendable, Equatable {
    public let gameTitle: String
    public let gameID: Int
    public let phase: LaunchPhase
    public let gameCover: GameCoverSpec
    public let localArtworkURL: URL?

    public init(
        gameTitle: String,
        gameID: Int,
        phase: LaunchPhase = .starting,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil
    ) {
        self.gameTitle = Self.sanitizeTitle(gameTitle)
        self.gameID = gameID
        self.phase = phase
        self.gameCover = gameCover ?? GameLibraryCatalog.coverSpec(forAppID: gameID)
        self.localArtworkURL = localArtworkURL
    }

    public init(
        game: GameLibraryItem,
        phase: LaunchPhase = .starting
    ) {
        self.init(
            gameTitle: game.title,
            gameID: Int(game.id) ?? 0,
            phase: phase,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL
        )
    }

    public var subtitle: String {
        phase.subtitle
    }

    public var isRunning: Bool {
        phase == .running
    }

    public var actionLabel: String {
        "Stop"
    }

    /// Strips middots and technical telemetry so Card 03 copy stays strictly consumer-clean.
    public static func sanitizeTitle(_ raw: String) -> String {
        let primary = raw.split(separator: "·", maxSplits: 1, omittingEmptySubsequences: false).first
            .map(String.init) ?? raw
        return primary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Locked Card 04: Library Synced (Steam Crest, No Tick, Quiet X) Metadata

public enum SyncToastEvent: Sendable, Equatable {
    case library(gameCount: Int)
    case newGame(title: String)
    case cloudSaves(gameTitle: String)

    public var title: String {
        switch self {
        case .library:
            return "Library synced"
        case .newGame:
            return "New game found"
        case .cloudSaves:
            return "Cloud saves synced"
        }
    }

    public var subtitle: String {
        switch self {
        case .library(let gameCount):
            let count = max(0, gameCount)
            return count == 1 ? "1 Steam game up to date" : "\(count) Steam games up to date"
        case .newGame(let title):
            let clean = SyncToastMetadata.sanitizeCopy(title)
            return "\(clean) added to library"
        case .cloudSaves(let gameTitle):
            let clean = SyncToastMetadata.sanitizeCopy(gameTitle)
            return "\(clean) up to date"
        }
    }
}

public struct SyncToastMetadata: Sendable, Equatable {
    public let event: SyncToastEvent
    public let title: String
    public let subtitle: String

    public init(event: SyncToastEvent) {
        self.event = event
        self.title = event.title
        self.subtitle = event.subtitle
    }

    /// Strips middots and trailing technical fragments so Card 04 copy stays strictly consumer-clean.
    public static func sanitizeCopy(_ raw: String) -> String {
        let primary = raw.split(separator: "·", maxSplits: 1, omittingEmptySubsequences: false).first
            .map(String.init) ?? raw
        return primary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Locked Card 05: Battery Low (Coral Controller + Quiet X) Metadata

public struct BatteryLowToastMetadata: Sendable, Equatable {
    public let controller: HardwareControllerKind
    public let batteryPercent: Int

    public init(controller: HardwareControllerKind, batteryPercent: Int) {
        self.controller = controller
        self.batteryPercent = max(
            SteamNavyPopupSpec.batteryLowMinPercent,
            min(SteamNavyPopupSpec.batteryLowMaxPercent, batteryPercent)
        )
    }

    public var displayTitle: String {
        controller.displayName
    }

    public var isCritical: Bool {
        batteryPercent <= SteamNavyPopupSpec.batteryCriticalThreshold
    }

    public var remainingLabel: String {
        isCritical ? "\(batteryPercent)% left" : "\(batteryPercent)% remaining"
    }
}

// MARK: - Locked Card 06: Steam Offline (Solid Cut Cloud + Soft Retry) Metadata

public enum OfflineToastReason: String, Sendable, Equatable, CaseIterable, Identifiable {
    case connection
    case cloudSavesPaused

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .connection:
            return "Check your connection"
        case .cloudSavesPaused:
            return "Cloud saves paused"
        }
    }
}

public struct OfflineToastMetadata: Sendable, Equatable {
    public let reason: OfflineToastReason

    public init(reason: OfflineToastReason = .connection) {
        self.reason = reason
    }

    public var title: String {
        "Steam offline"
    }

    public var subtitle: String {
        reason.subtitle
    }

    public var actionLabel: String {
        "Retry"
    }
}

// MARK: - Locked Card 07: Launch Failed (Art Coral Ring + Soft Retry) Metadata

public enum LaunchFailureReason: String, Sendable, Equatable, CaseIterable, Identifiable {
    case couldNotLaunch
    case closedUnexpectedly

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .couldNotLaunch:
            return "Couldn't launch"
        case .closedUnexpectedly:
            return "Closed unexpectedly"
        }
    }
}

public struct LaunchFailedToastMetadata: Sendable, Equatable {
    public let gameTitle: String
    public let gameID: Int
    public let reason: LaunchFailureReason
    public let gameCover: GameCoverSpec
    public let localArtworkURL: URL?

    public init(
        gameTitle: String,
        gameID: Int,
        reason: LaunchFailureReason = .couldNotLaunch,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil
    ) {
        self.gameTitle = Self.sanitizeTitle(gameTitle)
        self.gameID = gameID
        self.reason = reason
        self.gameCover = gameCover ?? GameLibraryCatalog.coverSpec(forAppID: gameID)
        self.localArtworkURL = localArtworkURL
    }

    public init(
        game: GameLibraryItem,
        reason: LaunchFailureReason = .couldNotLaunch
    ) {
        self.init(
            gameTitle: game.title,
            gameID: Int(game.id) ?? 0,
            reason: reason,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL
        )
    }

    public var subtitle: String {
        reason.subtitle
    }

    public var actionLabel: String {
        "Retry"
    }

    /// Strips middots and technical telemetry so Card 07 copy stays strictly consumer-clean.
    public static func sanitizeTitle(_ raw: String) -> String {
        let primary = raw.split(separator: "·", maxSplits: 1, omittingEmptySubsequences: false).first
            .map(String.init) ?? raw
        return primary.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

// MARK: - Locked Card 08: Sign in Again (Steam Coral + Soft Sign in) Metadata

public enum SessionExpiredReason: String, Sendable, Equatable, CaseIterable, Identifiable {
    case expired
    case confirmInApp

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .expired:
            return "Your Steam session expired"
        case .confirmInApp:
            return "Confirm in Steam app"
        }
    }
}

public struct SessionExpiredToastMetadata: Sendable, Equatable {
    public let reason: SessionExpiredReason

    public init(reason: SessionExpiredReason = .expired) {
        self.reason = reason
    }

    public var title: String {
        "Sign in again"
    }

    public var subtitle: String {
        reason.subtitle
    }

    public var actionLabel: String {
        "Sign in"
    }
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
    /// Optional Card 02 structured progress payload (Artwork Ring + live percent -> Play/Restart CTA).
    public let progressMetadata: ProgressToastMetadata?
    /// Optional Card 03 structured game launch payload (Artwork Sweep + Coral Stop pill).
    public let launchMetadata: LaunchToastMetadata?
    /// Optional Card 04 structured sync payload (Official monochrome Steam Crest, no tick, quiet dismiss X).
    public let syncMetadata: SyncToastMetadata?
    /// Optional Card 05 structured low-battery warning payload (Coral Controller ring + quiet dismiss X).
    public let batteryLowMetadata: BatteryLowToastMetadata?
    /// Optional Card 06 structured offline warning payload (Solid Cut cloud + Soft Retry pill).
    public let offlineMetadata: OfflineToastMetadata?
    /// Optional Card 07 structured launch failure warning payload (Art Coral Ring + Soft Retry pill).
    public let launchFailedMetadata: LaunchFailedToastMetadata?
    /// Optional Card 08 structured session expiration warning payload (Steam Coral + Soft Sign in pill).
    public let sessionExpiredMetadata: SessionExpiredToastMetadata?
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
        progressMetadata: ProgressToastMetadata? = nil,
        launchMetadata: LaunchToastMetadata? = nil,
        syncMetadata: SyncToastMetadata? = nil,
        batteryLowMetadata: BatteryLowToastMetadata? = nil,
        offlineMetadata: OfflineToastMetadata? = nil,
        launchFailedMetadata: LaunchFailedToastMetadata? = nil,
        sessionExpiredMetadata: SessionExpiredToastMetadata? = nil,
        isPaused: Bool = false,
        remainingDuration: TimeInterval? = nil,
        resumedAt: Date? = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = sessionExpiredMetadata?.title
            ?? launchFailedMetadata?.gameTitle
            ?? offlineMetadata?.title
            ?? batteryLowMetadata?.displayTitle
            ?? syncMetadata?.title
            ?? launchMetadata?.gameTitle
            ?? progressMetadata?.displayTitle
            ?? controllerMetadata?.displayTitle
            ?? title
        self.subtitle = sessionExpiredMetadata?.subtitle
            ?? launchFailedMetadata?.subtitle
            ?? offlineMetadata?.subtitle
            ?? batteryLowMetadata?.remainingLabel
            ?? syncMetadata?.subtitle
            ?? launchMetadata?.subtitle
            ?? progressMetadata?.subject
            ?? subtitle
        self.actionLabel = (batteryLowMetadata != nil || syncMetadata != nil)
            ? nil
            : (sessionExpiredMetadata?.actionLabel
                ?? launchFailedMetadata?.actionLabel
                ?? offlineMetadata?.actionLabel
                ?? launchMetadata?.actionLabel
                ?? progressMetadata.map { $0.isComplete ? $0.doneActionLabel : nil }
                ?? actionLabel)
        self.isWarning = isWarning
            || (sessionExpiredMetadata != nil)
            || (launchFailedMetadata != nil)
            || (offlineMetadata != nil)
            || (batteryLowMetadata != nil)
            || (controllerMetadata?.isLowBattery ?? false)
        self.duration = max(0.1, duration)
        self.progress = launchMetadata.map { $0.isRunning ? 1.0 : SteamNavyPopupSpec.launchOrbitArcFraction }
            ?? progressMetadata?.progress
            ?? progress
        self.controllerMetadata = controllerMetadata
        self.progressMetadata = progressMetadata
        self.launchMetadata = launchMetadata
        self.syncMetadata = syncMetadata
        self.batteryLowMetadata = batteryLowMetadata
        self.offlineMetadata = offlineMetadata
        self.launchFailedMetadata = launchFailedMetadata
        self.sessionExpiredMetadata = sessionExpiredMetadata
        self.isPaused = isPaused
        self.remainingDuration = max(0, remainingDuration ?? max(0.1, duration))
        self.resumedAt = isPaused ? nil : resumedAt
    }

    public var shouldAutoDismiss: Bool {
        if let launchMetadata {
            return launchMetadata.isRunning
        }
        if let progressMetadata {
            return progressMetadata.isComplete
        }
        return progress == nil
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

    /// Convenience initializer for locked Card 02 (`Progress & Shaders`) popups with Artwork Ring metadata.
    public static func progressTask(
        id: UUID = UUID(),
        metadata: ProgressToastMetadata,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        now: Date = Date()
    ) -> PopupToastItem {
        PopupToastItem(
            id: id,
            kind: .progress,
            title: metadata.displayTitle,
            subtitle: metadata.subject,
            actionLabel: metadata.isComplete ? metadata.doneActionLabel : nil,
            isWarning: false,
            duration: duration,
            progress: metadata.progress,
            progressMetadata: metadata,
            isPaused: !metadata.isComplete,
            remainingDuration: duration,
            resumedAt: metadata.isComplete ? now : nil
        )
    }

    /// Convenience initializer for locked Card 03 (`Game Launch` - Coral Stop) popups with Artwork Sweep metadata.
    public static func gameLaunch(
        id: UUID = UUID(),
        metadata: LaunchToastMetadata,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        now: Date = Date()
    ) -> PopupToastItem {
        PopupToastItem(
            id: id,
            kind: .launch,
            title: metadata.gameTitle,
            subtitle: metadata.subtitle,
            actionLabel: metadata.actionLabel,
            isWarning: false,
            duration: duration,
            progress: metadata.isRunning ? 1.0 : SteamNavyPopupSpec.launchOrbitArcFraction,
            launchMetadata: metadata,
            isPaused: !metadata.isRunning,
            remainingDuration: duration,
            resumedAt: metadata.isRunning ? now : nil
        )
    }

    /// Convenience initializer for locked Card 04 (`Library Synced` - Steam Crest, No Tick, Quiet X) popups.
    public static func librarySynced(
        id: UUID = UUID(),
        event: SyncToastEvent,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = SyncToastMetadata(event: event)
        return PopupToastItem(
            id: id,
            kind: .sync,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: nil,
            isWarning: false,
            duration: duration,
            progress: progress,
            syncMetadata: meta,
            isPaused: false,
            remainingDuration: duration,
            resumedAt: now
        )
    }

    /// Convenience initializer for locked Card 05 (`Battery Low` - Coral Controller + Quiet X) popups.
    public static func controllerBatteryLow(
        id: UUID = UUID(),
        controller: HardwareControllerKind,
        batteryPercent: Int,
        duration: TimeInterval = SteamNavyPopupSpec.batteryLowDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = BatteryLowToastMetadata(controller: controller, batteryPercent: batteryPercent)
        return PopupToastItem(
            id: id,
            kind: .warning,
            title: meta.displayTitle,
            subtitle: meta.remainingLabel,
            actionLabel: nil,
            isWarning: true,
            duration: duration,
            progress: progress,
            batteryLowMetadata: meta,
            isPaused: false,
            remainingDuration: duration,
            resumedAt: now
        )
    }

    /// Convenience initializer for locked Card 06 (`Steam Offline` - Solid Cut + Soft Retry) popups.
    public static func steamOffline(
        id: UUID = UUID(),
        reason: OfflineToastReason = .connection,
        duration: TimeInterval = SteamNavyPopupSpec.offlineDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = OfflineToastMetadata(reason: reason)
        return PopupToastItem(
            id: id,
            kind: .warning,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            offlineMetadata: meta,
            isPaused: false,
            remainingDuration: duration,
            resumedAt: now
        )
    }

    /// Convenience initializer for locked Card 07 (`Launch Failed` - Art Coral Ring + Soft Retry) popups.
    public static func launchFailed(
        id: UUID = UUID(),
        gameTitle: String,
        gameID: Int,
        reason: LaunchFailureReason = .couldNotLaunch,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil,
        duration: TimeInterval = SteamNavyPopupSpec.launchFailedDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = LaunchFailedToastMetadata(
            gameTitle: gameTitle,
            gameID: gameID,
            reason: reason,
            gameCover: gameCover,
            localArtworkURL: localArtworkURL
        )
        return PopupToastItem(
            id: id,
            kind: .warning,
            title: meta.gameTitle,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            launchFailedMetadata: meta,
            isPaused: false,
            remainingDuration: duration,
            resumedAt: now
        )
    }

    public static func launchFailed(
        id: UUID = UUID(),
        game: GameLibraryItem,
        reason: LaunchFailureReason = .couldNotLaunch,
        duration: TimeInterval = SteamNavyPopupSpec.launchFailedDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        launchFailed(
            id: id,
            gameTitle: game.title,
            gameID: Int(game.id) ?? 0,
            reason: reason,
            gameCover: game.cover,
            localArtworkURL: game.localArtworkURL,
            duration: duration,
            progress: progress,
            now: now
        )
    }

    /// Convenience initializer for locked Card 08 (`Sign in Again` - Steam Coral + Soft Sign in) popups.
    public static func sessionExpired(
        id: UUID = UUID(),
        reason: SessionExpiredReason = .expired,
        duration: TimeInterval = SteamNavyPopupSpec.sessionExpiredDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = SessionExpiredToastMetadata(reason: reason)
        return PopupToastItem(
            id: id,
            kind: .warning,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            sessionExpiredMetadata: meta,
            isPaused: false,
            remainingDuration: duration,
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
    private var hoveredIDs: Set<UUID> = []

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
        syncMetadata: SyncToastMetadata? = nil,
        batteryLowMetadata: BatteryLowToastMetadata? = nil,
        offlineMetadata: OfflineToastMetadata? = nil,
        launchFailedMetadata: LaunchFailedToastMetadata? = nil,
        sessionExpiredMetadata: SessionExpiredToastMetadata? = nil,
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
            syncMetadata: syncMetadata,
            batteryLowMetadata: batteryLowMetadata,
            offlineMetadata: offlineMetadata,
            launchFailedMetadata: launchFailedMetadata,
            sessionExpiredMetadata: sessionExpiredMetadata,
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
    public func enqueueSync(
        event: SyncToastEvent,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = SyncToastMetadata(event: event)
        return enqueue(
            kind: .sync,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: nil,
            isWarning: false,
            duration: duration,
            progress: progress,
            syncMetadata: meta,
            now: now
        )
    }

    @discardableResult
    public func presentBatteryLowToast(
        controller: HardwareControllerKind,
        batteryPercent: Int,
        duration: TimeInterval = SteamNavyPopupSpec.batteryLowDuration,
        progress: Double? = nil,
        now: Date = Date()
    ) -> PopupToastItem {
        let meta = BatteryLowToastMetadata(controller: controller, batteryPercent: batteryPercent)
        return enqueue(
            kind: .warning,
            title: meta.displayTitle,
            subtitle: meta.remainingLabel,
            actionLabel: nil,
            isWarning: true,
            duration: duration,
            progress: progress,
            batteryLowMetadata: meta,
            now: now
        )
    }

    @discardableResult
    public func presentOfflineToast(
        reason: OfflineToastReason = .connection,
        duration: TimeInterval = SteamNavyPopupSpec.offlineDuration,
        progress: Double? = nil,
        now: Date = Date(),
        onRetry: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let meta = OfflineToastMetadata(reason: reason)
        return enqueue(
            kind: .warning,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            offlineMetadata: meta,
            now: now,
            onAction: onRetry
        )
    }

    @discardableResult
    public func presentLaunchFailedToast(
        gameTitle: String,
        gameID: Int,
        reason: LaunchFailureReason = .couldNotLaunch,
        gameCover: GameCoverSpec? = nil,
        localArtworkURL: URL? = nil,
        duration: TimeInterval = SteamNavyPopupSpec.launchFailedDuration,
        progress: Double? = nil,
        now: Date = Date(),
        onRetry: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let meta = LaunchFailedToastMetadata(
            gameTitle: gameTitle,
            gameID: gameID,
            reason: reason,
            gameCover: gameCover,
            localArtworkURL: localArtworkURL
        )
        return enqueue(
            kind: .warning,
            title: meta.gameTitle,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            launchFailedMetadata: meta,
            now: now,
            onAction: onRetry
        )
    }

    @discardableResult
    public func presentSessionExpiredToast(
        reason: SessionExpiredReason = .expired,
        duration: TimeInterval = SteamNavyPopupSpec.sessionExpiredDuration,
        progress: Double? = nil,
        now: Date = Date(),
        onSignIn: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        let meta = SessionExpiredToastMetadata(reason: reason)
        return enqueue(
            kind: .warning,
            title: meta.title,
            subtitle: meta.subtitle,
            actionLabel: meta.actionLabel,
            isWarning: true,
            duration: duration,
            progress: progress,
            sessionExpiredMetadata: meta,
            now: now,
            onAction: onSignIn
        )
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

    @discardableResult
    public func upsertProgressToast(
        id: UUID = UUID(),
        metadata: ProgressToastMetadata,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        now: Date = Date(),
        onAction: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        if let onAction {
            actions[id] = onAction
        }

        let isHovered = hoveredIDs.contains(id)
        let shouldPause = !metadata.isComplete || isHovered

        if let index = items.firstIndex(where: { $0.id == id }) {
            let previous = items[index]
            let wasComplete = previous.progressMetadata?.isComplete == true

            let updated = PopupToastItem(
                id: id,
                kind: .progress,
                title: metadata.displayTitle,
                subtitle: metadata.subject,
                actionLabel: metadata.isComplete ? metadata.doneActionLabel : nil,
                isWarning: false,
                duration: duration,
                progress: metadata.progress,
                progressMetadata: metadata,
                isPaused: shouldPause,
                remainingDuration: (wasComplete && metadata.isComplete) ? previous.remainingDuration : duration,
                resumedAt: shouldPause ? nil : (wasComplete ? (previous.resumedAt ?? now) : now)
            )

            items[index] = updated

            if !metadata.isComplete {
                dismissTasks[id]?.cancel()
                dismissTasks.removeValue(forKey: id)
            } else if !wasComplete && autoScheduleTimers && !isHovered {
                scheduleDismiss(for: id, after: updated.remainingDuration)
            }

            return updated
        }

        // Evict oldest live popup(s) to keep stack strictly within maxVisible (3)
        while items.count >= maxVisible {
            if let oldest = items.first {
                removeImmediately(id: oldest.id)
            } else {
                break
            }
        }

        let item = PopupToastItem(
            id: id,
            kind: .progress,
            title: metadata.displayTitle,
            subtitle: metadata.subject,
            actionLabel: metadata.isComplete ? metadata.doneActionLabel : nil,
            isWarning: false,
            duration: duration,
            progress: metadata.progress,
            progressMetadata: metadata,
            isPaused: shouldPause,
            remainingDuration: duration,
            resumedAt: shouldPause ? nil : now
        )

        withAnimation(SteaMetalTheme.Motion.glide) {
            items.append(item)
        }

        if metadata.isComplete && autoScheduleTimers && !isHovered {
            scheduleDismiss(for: id, after: item.remainingDuration)
        }

        return item
    }

    @discardableResult
    public func upsertLaunchToast(
        id: UUID = UUID(),
        metadata: LaunchToastMetadata,
        duration: TimeInterval = SteamNavyPopupSpec.defaultDuration,
        now: Date = Date(),
        onStop: (@MainActor () -> Void)? = nil
    ) -> PopupToastItem {
        if let onStop {
            actions[id] = onStop
        }

        let isHovered = hoveredIDs.contains(id)
        let shouldPause = !metadata.isRunning || isHovered

        if let index = items.firstIndex(where: { $0.id == id }) {
            let previous = items[index]
            let wasRunning = previous.launchMetadata?.isRunning == true

            let updated = PopupToastItem(
                id: id,
                kind: .launch,
                title: metadata.gameTitle,
                subtitle: metadata.subtitle,
                actionLabel: metadata.actionLabel,
                isWarning: false,
                duration: duration,
                progress: metadata.isRunning ? 1.0 : SteamNavyPopupSpec.launchOrbitArcFraction,
                launchMetadata: metadata,
                isPaused: shouldPause,
                remainingDuration: (wasRunning && metadata.isRunning) ? previous.remainingDuration : duration,
                resumedAt: shouldPause ? nil : (wasRunning ? (previous.resumedAt ?? now) : now)
            )

            items[index] = updated

            if !metadata.isRunning {
                dismissTasks[id]?.cancel()
                dismissTasks.removeValue(forKey: id)
            } else if !wasRunning && autoScheduleTimers && !isHovered {
                scheduleDismiss(for: id, after: updated.remainingDuration)
            }

            return updated
        }

        // Evict oldest live popup(s) to keep stack strictly within maxVisible (3)
        while items.count >= maxVisible {
            if let oldest = items.first {
                removeImmediately(id: oldest.id)
            } else {
                break
            }
        }

        let item = PopupToastItem(
            id: id,
            kind: .launch,
            title: metadata.gameTitle,
            subtitle: metadata.subtitle,
            actionLabel: metadata.actionLabel,
            isWarning: false,
            duration: duration,
            progress: metadata.isRunning ? 1.0 : SteamNavyPopupSpec.launchOrbitArcFraction,
            launchMetadata: metadata,
            isPaused: shouldPause,
            remainingDuration: duration,
            resumedAt: shouldPause ? nil : now
        )

        withAnimation(SteaMetalTheme.Motion.glide) {
            items.append(item)
        }

        if metadata.isRunning && autoScheduleTimers && !isHovered {
            scheduleDismiss(for: id, after: item.remainingDuration)
        }

        return item
    }

    public func dismiss(id: UUID) {
        dismissTasks[id]?.cancel()
        dismissTasks.removeValue(forKey: id)
        actions.removeValue(forKey: id)
        hoveredIDs.remove(id)
        withAnimation(SteaMetalTheme.Motion.glide) {
            items.removeAll { $0.id == id }
        }
    }

    public func setPaused(_ paused: Bool, for id: UUID, now: Date = Date()) {
        if paused {
            hoveredIDs.insert(id)
        } else {
            hoveredIDs.remove(id)
        }

        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var item = items[index]

        // Running Card 02 progress and Card 03 starting toasts stay exempt from auto-dismiss until ready
        if let progressMeta = item.progressMetadata, !progressMeta.isComplete {
            dismissTasks[id]?.cancel()
            dismissTasks.removeValue(forKey: id)
            item.isPaused = true
            item.resumedAt = nil
            items[index] = item
            return
        }
        if let launchMeta = item.launchMetadata, !launchMeta.isRunning {
            dismissTasks[id]?.cancel()
            dismissTasks.removeValue(forKey: id)
            item.isPaused = true
            item.resumedAt = nil
            items[index] = item
            return
        }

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
            if autoScheduleTimers && item.shouldAutoDismiss {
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
        hoveredIDs.removeAll()
        withAnimation(SteaMetalTheme.Motion.glide) {
            items.removeAll()
        }
    }

    private func removeImmediately(id: UUID) {
        dismissTasks[id]?.cancel()
        dismissTasks.removeValue(forKey: id)
        actions.removeValue(forKey: id)
        hoveredIDs.remove(id)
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
        if item.controllerMetadata != nil
            || item.batteryLowMetadata != nil
            || item.offlineMetadata != nil
            || item.launchFailedMetadata != nil
            || item.sessionExpiredMetadata != nil {
            return SteamNavyPopupSpec.primaryInk
        }
        return item.isWarning ? SteamNavyPopupSpec.warningAccent : SteamNavyPopupSpec.primaryInk
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SteamNavyPopupSpec.cardCornerRadius, style: .continuous)

        HStack(spacing: SteamNavyPopupSpec.contentSpacing) {
            ringTimerVessel

            if let sessionMeta = item.sessionExpiredMetadata {
                sessionExpiredCopyColumn(sessionMeta)
            } else if let launchFailedMeta = item.launchFailedMetadata {
                launchFailedCopyColumn(launchFailedMeta)
            } else if let offlineMeta = item.offlineMetadata {
                offlineCopyColumn(offlineMeta)
            } else if let batteryLowMeta = item.batteryLowMetadata {
                batteryLowCopyColumn(batteryLowMeta)
            } else if let syncMeta = item.syncMetadata {
                syncCopyColumn(syncMeta)
            } else if let launchMeta = item.launchMetadata {
                launchCopyColumn(launchMeta)
            } else if let progressMeta = item.progressMetadata {
                progressCopyColumn(progressMeta)
            } else if let meta = item.controllerMetadata {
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

    private func sessionExpiredCopyColumn(_ meta: SessionExpiredToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.title)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func launchFailedCopyColumn(_ meta: LaunchFailedToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.gameTitle)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func offlineCopyColumn(_ meta: OfflineToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.title)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func batteryLowCopyColumn(_ meta: BatteryLowToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(meta.displayTitle)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            HStack(spacing: 5) {
                BatteryGlyphView(percent: meta.batteryPercent, isLow: true)
                Text(meta.remainingLabel)
                    .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(SteamNavyPopupSpec.lowBatteryTextInk)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func syncCopyColumn(_ meta: SyncToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.title)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func launchCopyColumn(_ meta: LaunchToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.gameTitle)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subtitle)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressCopyColumn(_ meta: ProgressToastMetadata) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(meta.displayTitle)
                .font(.system(size: SteamNavyPopupSpec.titleFontSize, weight: .semibold))
                .tracking(SteamNavyPopupSpec.titleTracking)
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .lineLimit(1)

            Text(meta.subject)
                .font(.system(size: SteamNavyPopupSpec.subtitleFontSize, weight: .medium))
                .foregroundStyle(SteamNavyPopupSpec.progressSubjectInk)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        if let launchMeta = item.launchMetadata {
            launchArtworkSweepVessel(launchMeta)
        } else if let progressMeta = item.progressMetadata {
            progressArtworkRingVessel(progressMeta)
        } else if !isSnapshot && !item.isPaused && item.progress == nil {
            TimelineView(.animation) { timeline in
                ringVesselBody(fraction: item.currentRemainingFraction(at: timeline.date))
            }
        } else {
            ringVesselBody(fraction: item.currentRemainingFraction())
        }
    }

    private func launchArtworkSweepVessel(_ meta: LaunchToastMetadata) -> some View {
        ZStack {
            // 33pt track ring (r = 16.5pt inside 38x38 vessel, 1.75pt stroke)
            Circle()
                .stroke(
                    SteamNavyPopupSpec.ringTrackStroke,
                    lineWidth: SteamNavyPopupSpec.ringStrokeWidth
                )
                .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)

            if meta.isRunning {
                // Settled complete 100% white ring once live
                Circle()
                    .trim(from: 0, to: 1.0)
                    .stroke(
                        SteamNavyPopupSpec.primaryInk,
                        style: StrokeStyle(
                            lineWidth: SteamNavyPopupSpec.ringStrokeWidth,
                            lineCap: .round
                        )
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)
            } else {
                // Smooth continuous 1.35s orbiting ~33% white arc while starting
                LaunchOrbitArcView()
            }

            // 26x26 circular miniature game artwork
            ZStack {
                Circle()
                    .fill(SteamNavyPopupSpec.progressArtBackdrop)
                GameCoverArtView(cover: meta.gameCover, localArtworkURL: meta.localArtworkURL)
            }
            .frame(
                width: SteamNavyPopupSpec.progressArtworkDiameter,
                height: SteamNavyPopupSpec.progressArtworkDiameter
            )
            .clipShape(Circle())
        }
        .frame(width: SteamNavyPopupSpec.ringVesselSize, height: SteamNavyPopupSpec.ringVesselSize)
    }

    private func progressArtworkRingVessel(_ meta: ProgressToastMetadata) -> some View {
        ZStack {
            // 33pt track ring (r = 16.5pt inside 38x38 vessel, 1.75pt stroke)
            Circle()
                .stroke(
                    SteamNavyPopupSpec.ringTrackStroke,
                    lineWidth: SteamNavyPopupSpec.ringStrokeWidth
                )
                .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)

            // Forward-filling clockwise 0% -> 100% progress arc from 12 o'clock (-90 deg)
            Circle()
                .trim(from: 0, to: CGFloat(meta.progress))
                .stroke(
                    SteamNavyPopupSpec.primaryInk,
                    style: StrokeStyle(
                        lineWidth: SteamNavyPopupSpec.ringStrokeWidth,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))
                .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)
                .animation(isSnapshot ? nil : .linear(duration: 0.14), value: meta.progress)

            if let cover = meta.gameCover, meta.usesGameArtwork {
                ZStack {
                    Circle()
                        .fill(SteamNavyPopupSpec.progressArtBackdrop)

                    GameCoverArtView(cover: cover, localArtworkURL: meta.localArtworkURL)
                        .opacity(
                            meta.isComplete
                                ? SteamNavyPopupSpec.progressArtCompleteOpacity
                                : SteamNavyPopupSpec.progressArtActiveOpacity
                        )
                        .animation(isSnapshot ? nil : .easeInOut(duration: 0.20), value: meta.isComplete)

                    if meta.isComplete {
                        ProgressCompletionCheckView()
                    }
                }
                .frame(
                    width: SteamNavyPopupSpec.progressArtworkDiameter,
                    height: SteamNavyPopupSpec.progressArtworkDiameter
                )
                .clipShape(Circle())
            } else if meta.isComplete {
                ProgressCompletionCheckView()
            } else {
                BrandIconView(size: SteamNavyPopupSpec.progressBrandDiameter)
            }
        }
        .frame(width: SteamNavyPopupSpec.ringVesselSize, height: SteamNavyPopupSpec.ringVesselSize)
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
        case .progress:
            ProgressCompletionCheckView()
        case .sync:
            MonochromeSteamCrestView(size: SteamNavyPopupSpec.syncCrestSize)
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
            if item.sessionExpiredMetadata != nil {
                MonochromeSteamCrestView(size: SteamNavyPopupSpec.syncCrestSize)
            } else if let meta = item.launchFailedMetadata {
                ZStack {
                    Circle()
                        .fill(SteamNavyPopupSpec.progressArtBackdrop)
                    GameCoverArtView(cover: meta.gameCover, localArtworkURL: meta.localArtworkURL)
                }
                .frame(
                    width: SteamNavyPopupSpec.progressArtworkDiameter,
                    height: SteamNavyPopupSpec.progressArtworkDiameter
                )
                .clipShape(Circle())
            } else if item.offlineMetadata != nil {
                SolidCutCloudIconView(size: SteamNavyPopupSpec.offlineCloudSize)
            } else if let meta = item.batteryLowMetadata {
                HardwareControllerIconView(kind: meta.controller, baseWidth: 23.0)
                    .foregroundStyle(SteamNavyPopupSpec.primaryInk)
            } else {
                PopupAlertGlyph()
                    .frame(width: 15, height: 15)
            }
        }
    }

    // MARK: - Right Slot: Coral Stop (Card 03), Live % -> Play/Restart (Card 02), Setup (Card 01), Action / Dismiss X

    @ViewBuilder
    private var trailingControl: some View {
        if let sessionMeta = item.sessionExpiredMetadata {
            softRetryCTAButton(label: sessionMeta.actionLabel)
        } else if let launchFailedMeta = item.launchFailedMetadata {
            softRetryCTAButton(label: launchFailedMeta.actionLabel)
        } else if let offlineMeta = item.offlineMetadata {
            softRetryCTAButton(label: offlineMeta.actionLabel)
        } else if let launchMeta = item.launchMetadata {
            coralStopCTAButton(label: launchMeta.actionLabel)
        } else if let progressMeta = item.progressMetadata {
            if progressMeta.isComplete {
                solidWhiteCTAButton(label: progressMeta.doneActionLabel)
            } else {
                Text(progressMeta.percentText)
                    .font(.system(size: SteamNavyPopupSpec.progressPercentFontSize, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                    .padding(.trailing, SteamNavyPopupSpec.progressPercentTrailingPadding)
                    .fixedSize()
            }
        } else if let actionLabel = item.actionLabel, !actionLabel.isEmpty {
            let isSolidWhiteCTA = item.controllerMetadata != nil
            if isSolidWhiteCTA {
                solidWhiteCTAButton(label: actionLabel)
            } else {
                Button(action: onAction) {
                    Text(actionLabel)
                        .font(.system(size: SteamNavyPopupSpec.actionFontSize, weight: .semibold))
                        .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule()
                                .fill(
                                    isActionHovered
                                        ? SteamNavyPopupSpec.actionPillHoverFill
                                        : SteamNavyPopupSpec.actionPillFill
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
            }
        } else {
            let usesQuietDismiss = item.syncMetadata != nil || item.batteryLowMetadata != nil
            let baseDismissOpacity = usesQuietDismiss
                ? SteamNavyPopupSpec.syncDismissBaseOpacity
                : SteamNavyPopupSpec.dismissIconBaseOpacity
            Button(action: onDismiss) {
                ZStack {
                    if usesQuietDismiss && isDismissHovered {
                        Circle()
                            .fill(SteamNavyPopupSpec.syncDismissHoverFill)
                    }
                    PopupDismissXGlyph()
                        .stroke(
                            SteamNavyPopupSpec.primaryInk,
                            style: StrokeStyle(lineWidth: 2.1, lineCap: .round)
                        )
                        .frame(width: 11, height: 11)
                        .opacity(isDismissHovered ? 1.0 : baseDismissOpacity)
                }
                .frame(width: 24, height: 24)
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

    private func softRetryCTAButton(label: String) -> some View {
        Button(action: onAction) {
            Text(label)
                .font(.system(size: SteamNavyPopupSpec.actionFontSize, weight: .semibold))
                .foregroundStyle(SteamNavyPopupSpec.primaryInk)
                .padding(.horizontal, SteamNavyPopupSpec.softRetryCTAHorizontalPadding)
                .frame(height: SteamNavyPopupSpec.softRetryCTAHeight)
                .background(
                    Capsule()
                        .fill(
                            isActionHovered
                                ? SteamNavyPopupSpec.softRetryHoverFill
                                : SteamNavyPopupSpec.softRetryFill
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
    }

    private func coralStopCTAButton(label: String) -> some View {
        Button(action: onAction) {
            Text(label)
                .font(.system(size: SteamNavyPopupSpec.actionFontSize, weight: .semibold))
                .foregroundStyle(SteamNavyPopupSpec.coralStopInk)
                .padding(.horizontal, SteamNavyPopupSpec.launchCTAHorizontalPadding)
                .frame(height: SteamNavyPopupSpec.launchCTAHeight)
                .background(
                    Capsule()
                        .fill(
                            isActionHovered
                                ? SteamNavyPopupSpec.coralStopHoverFill
                                : SteamNavyPopupSpec.coralStopFill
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
    }

    private func solidWhiteCTAButton(label: String) -> some View {
        Button(action: onAction) {
            Text(label)
                .font(.system(size: SteamNavyPopupSpec.actionFontSize, weight: .semibold))
                .foregroundStyle(SteamNavyPopupSpec.setupCTAInk)
                .padding(.horizontal, SteamNavyPopupSpec.setupCTAHorizontalPadding)
                .frame(height: SteamNavyPopupSpec.setupCTAHeight)
                .background(
                    Capsule()
                        .fill(
                            isActionHovered
                                ? SteamNavyPopupSpec.setupCTAHoverFill
                                : SteamNavyPopupSpec.setupCTAFill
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
    }
}

/// Exact 24x24 sculpted cloud silhouette + diagonal knockout slash for Card 06 (`Steam Offline`).
/// Zero red inside the icon: pure #FFFFFF cloud and slash with transparent destinationOut moat.
public enum SolidCutCloudGeometry {
    public static let cloudSVGPath =
        "M6.6 18.25 H17.6 C19.75 18.25 21.5 16.55 21.5 14.45 C21.5 12.55 20.08 10.98 18.24 10.71 C17.88 7.55 15.22 5.1 11.98 5.1 C9.26 5.1 6.94 6.84 6.08 9.26 C3.96 9.56 2.35 11.38 2.35 13.58 C2.35 16.16 4.25 18.25 6.6 18.25 Z"
    public static let knockoutSVGPath = "M4.5 4.5 L19.5 19.5"
    public static let slashSVGPath = "M5.15 5.15 L18.85 18.85"
    public static let knockoutStrokeWidth: CGFloat = 3.7
    public static let slashStrokeWidth: CGFloat = 1.75

    public static let cloudPath: Path = SVGPathParser.parse(cloudSVGPath)
    public static let knockoutPath: Path = SVGPathParser.parse(knockoutSVGPath)
    public static let slashPath: Path = SVGPathParser.parse(slashSVGPath)
}

public struct SolidCutCloudIconView: View {
    public let size: CGFloat

    public init(size: CGFloat = SteamNavyPopupSpec.offlineCloudSize) {
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / 24.0
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.drawLayer { layer in
                layer.translateBy(x: dx, y: dy)
                layer.scaleBy(x: scale, y: scale)

                layer.fill(SolidCutCloudGeometry.cloudPath, with: .color(.white))

                layer.blendMode = .destinationOut
                layer.stroke(
                    SolidCutCloudGeometry.knockoutPath,
                    with: .color(.black),
                    style: StrokeStyle(
                        lineWidth: SolidCutCloudGeometry.knockoutStrokeWidth,
                        lineCap: .round
                    )
                )

                layer.blendMode = .normal
                layer.stroke(
                    SolidCutCloudGeometry.slashPath,
                    with: .color(.white),
                    style: StrokeStyle(
                        lineWidth: SolidCutCloudGeometry.slashStrokeWidth,
                        lineCap: .round
                    )
                )
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Exact official Valve 64x64 Steam mark rendered monochrome (#FFFFFF disc with transparent
/// destinationOut piston arm knockout) so any solid card surface shows through cleanly.
public struct MonochromeSteamCrestView: View {
    public let size: CGFloat

    public init(size: CGFloat = SteamNavyPopupSpec.syncCrestSize) {
        self.size = size
    }

    public var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let scale = side / 64.0
            let dx = (canvasSize.width - side) * 0.5
            let dy = (canvasSize.height - side) * 0.5

            context.drawLayer { layer in
                layer.translateBy(x: dx, y: dy)
                layer.scaleBy(x: scale, y: scale)
                layer.fill(OfficialSteamLogoGeometry.discPath, with: .color(.white))
                layer.blendMode = .destinationOut
                layer.fill(OfficialSteamLogoGeometry.armPath, with: .color(.black))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Continuous 1.35s smooth orbiting ~33% white arc for Card 03 (Game Launch - Starting).
private struct LaunchOrbitArcView: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot
    @State private var startDate = Date()

    var body: some View {
        if isSnapshot {
            arcCircle(angleDegrees: -90.0)
        } else {
            TimelineView(.animation) { timeline in
                let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
                let cycle = elapsed.truncatingRemainder(dividingBy: SteamNavyPopupSpec.launchOrbitDuration)
                let t = cycle / SteamNavyPopupSpec.launchOrbitDuration
                // Smooth ease-in-out curve matching cubic-bezier(0.45, 0.08, 0.55, 0.92)
                let eased = t < 0.5
                    ? 2.0 * t * t
                    : 1.0 - pow(-2.0 * t + 2.0, 2.0) / 2.0
                arcCircle(angleDegrees: -90.0 + eased * 360.0)
            }
        }
    }

    private func arcCircle(angleDegrees: Double) -> some View {
        Circle()
            .trim(from: 0, to: CGFloat(SteamNavyPopupSpec.launchOrbitArcFraction))
            .stroke(
                SteamNavyPopupSpec.primaryInk,
                style: StrokeStyle(
                    lineWidth: SteamNavyPopupSpec.ringStrokeWidth,
                    lineCap: .round
                )
            )
            .rotationEffect(.degrees(angleDegrees))
            .frame(width: SteamNavyPopupSpec.ringDiameter, height: SteamNavyPopupSpec.ringDiameter)
    }
}

/// Self-drawing white completion checkmark centered inside the Card 02 Artwork Ring.
private struct ProgressCompletionCheckView: View {
    @Environment(\.steametalSnapshotMode) private var isSnapshot
    @State private var drawProgress: CGFloat = 0

    var body: some View {
        PopupCheckGlyph()
            .trim(from: 0, to: isSnapshot ? 1.0 : drawProgress)
            .stroke(
                SteamNavyPopupSpec.primaryInk,
                style: StrokeStyle(
                    lineWidth: SteamNavyPopupSpec.progressCheckStrokeWidth,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .frame(
                width: SteamNavyPopupSpec.progressCheckSize,
                height: SteamNavyPopupSpec.progressCheckSize
            )
            .onAppear {
                if isSnapshot {
                    drawProgress = 1.0
                } else {
                    drawProgress = 0
                    withAnimation(SteaMetalTheme.Motion.glide.delay(0.11)) {
                        drawProgress = 1.0
                    }
                }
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
