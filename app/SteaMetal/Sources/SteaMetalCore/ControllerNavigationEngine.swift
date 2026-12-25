import Foundation
import GameController
import CoreHaptics
import Observation
import Darwin

// MARK: - Connected Controller Model (Consumer-Clean, Zero XInput/HID/P1/P2)

public enum ControllerPromptStyle: String, Sendable, CaseIterable, Identifiable {
    case auto = "Auto"
    case xbox = "Xbox"
    case playstation = "PlayStation"
    case nintendo = "Switch"

    public var id: String { rawValue }

    public var shortLabel: String {
        switch self {
        case .auto: return "Auto"
        case .xbox: return "Xbox"
        case .playstation: return "PS"
        case .nintendo: return "Switch"
        }
    }
}

public struct ConnectedControllerDevice: Sendable, Identifiable, Equatable {
    public let id: String
    public let kind: HardwareControllerKind
    public let name: String
    public let connection: ControllerConnectionType
    /// Wireless battery percentage (`nil` when wired via USB-C: locked rule).
    public let batteryPercent: Int?
    public let supportsHaptics: Bool
    public let deadzonePercent: Int
    public let promptStyle: ControllerPromptStyle
    public let vibrationEnabled: Bool

    public init(
        id: String,
        kind: HardwareControllerKind,
        name: String? = nil,
        connection: ControllerConnectionType,
        batteryPercent: Int? = nil,
        supportsHaptics: Bool = true,
        deadzonePercent: Int = 8,
        promptStyle: ControllerPromptStyle = .auto,
        vibrationEnabled: Bool = true
    ) {
        self.id = id
        self.kind = kind
        self.name = name ?? kind.displayName
        self.connection = connection
        self.batteryPercent = connection == .usbC ? nil : batteryPercent.map { max(0, min(100, $0)) }
        self.supportsHaptics = supportsHaptics
        self.deadzonePercent = max(0, min(25, deadzonePercent))
        self.promptStyle = promptStyle
        self.vibrationEnabled = vibrationEnabled
    }

    public var effectivePromptStyle: ControllerPromptStyle {
        guard promptStyle == .auto else { return promptStyle }
        switch kind {
        case .dualsense, .ds4: return .playstation
        case .switchPro, .joycon: return .nintendo
        case .xbox, .generic: return .xbox
        }
    }

    public static func samplePreviewDevices() -> [ConnectedControllerDevice] {
        [
            ConnectedControllerDevice(
                id: "preview-xbox",
                kind: .xbox,
                name: "Xbox Wireless",
                connection: .bluetooth,
                batteryPercent: 84,
                supportsHaptics: true
            ),
            ConnectedControllerDevice(
                id: "preview-dualsense",
                kind: .dualsense,
                name: "DualSense",
                connection: .usbC,
                batteryPercent: nil,
                supportsHaptics: true
            )
        ]
    }
}

// MARK: - Live Gamepad Diagnostic & Circularity Math (HardwareTester + Native Polling Hz)

public struct StickAxisVector: Sendable, Equatable {
    public var x: Double // -1.0 ... 1.0
    public var y: Double // -1.0 ... 1.0

    public init(x: Double = 0, y: Double = 0) {
        self.x = max(-1.0, min(1.0, x))
        self.y = max(-1.0, min(1.0, y))
    }

    public var magnitude: Double {
        hypot(x, y)
    }
}

public struct CircularityAnalyzer: Sendable, Equatable {
    public static let sectorCount = 36
    public private(set) var sectorMaxRadius: [Double]

    public init() {
        self.sectorMaxRadius = Array(repeating: 0, count: Self.sectorCount)
    }

    public mutating func reset() {
        for i in 0..<sectorMaxRadius.count {
            sectorMaxRadius[i] = 0
        }
    }

    /// Records a live stick vector into one of 36 angular 10-degree sectors when deflected past 55%.
    public mutating func record(_ vector: StickAxisVector) {
        let r = vector.magnitude
        guard r >= 0.55 else { return }
        var angle = atan2(vector.y, vector.x) // -pi ... pi
        if angle < 0 { angle += 2.0 * .pi }
        let idx = Int(((angle / (2.0 * .pi)) * Double(Self.sectorCount)).rounded()) % Self.sectorCount
        if r > sectorMaxRadius[idx] {
            sectorMaxRadius[idx] = min(1.42, r)
        }
    }

    public var coveredSectors: Int {
        sectorMaxRadius.reduce(0) { $0 + ($1 > 0.01 ? 1 : 0) }
    }

    /// Mean absolute radial deviation from ideal unit circle (`r = 1.0`) across sampled sectors, as percentage.
    public var averageErrorPercent: Double {
        var sumErr = 0.0
        var count = 0
        for r in sectorMaxRadius where r > 0.01 {
            sumErr += abs(r - 1.0)
            count += 1
        }
        guard count > 0 else { return 0.0 }
        return (sumErr / Double(count)) * 100.0
    }

    public static func sampleRealisticTrace(seedOffset: Double = 0.0) -> CircularityAnalyzer {
        var analyzer = CircularityAnalyzer()
        for i in 0..<sectorCount {
            let theta = (Double(i) / Double(sectorCount)) * 2.0 * .pi
            // Realistic slight diagonal gate expansion (~6.2% avg error)
            let r = 1.0 + 0.075 * abs(sin(2.0 * theta + seedOffset)) - 0.015
            analyzer.record(StickAxisVector(x: cos(theta) * r, y: sin(theta) * r))
        }
        return analyzer
    }
}

public enum GamepadButtonID: String, Sendable, CaseIterable, Hashable, Identifiable {
    case south   // A / Cross / B
    case east    // B / Circle / A
    case west    // X / Square / Y
    case north   // Y / Triangle / X
    case dpadUp
    case dpadDown
    case dpadLeft
    case dpadRight
    case leftShoulder
    case rightShoulder
    case leftThumbstickButton
    case rightThumbstickButton
    case menu
    case options
    case home

    public var id: String { rawValue }

    public func glyphLabel(for style: ControllerPromptStyle) -> String {
        switch (self, style) {
        case (.south, .playstation): return "×"
        case (.east, .playstation): return "○"
        case (.west, .playstation): return "□"
        case (.north, .playstation): return "△"
        case (.south, .nintendo): return "B"
        case (.east, .nintendo): return "A"
        case (.west, .nintendo): return "Y"
        case (.north, .nintendo): return "X"
        case (.south, _): return "A"
        case (.east, _): return "B"
        case (.west, _): return "X"
        case (.north, _): return "Y"
        case (.dpadUp, _): return "Up"
        case (.dpadDown, _): return "Down"
        case (.dpadLeft, _): return "Left"
        case (.dpadRight, _): return "Right"
        case (.leftShoulder, .playstation): return "L1"
        case (.rightShoulder, .playstation): return "R1"
        case (.leftShoulder, .nintendo): return "L"
        case (.rightShoulder, .nintendo): return "R"
        case (.leftShoulder, _): return "LB"
        case (.rightShoulder, _): return "RB"
        case (.leftThumbstickButton, _): return "L3"
        case (.rightThumbstickButton, _): return "R3"
        case (.menu, _): return "Menu"
        case (.options, _): return "View"
        case (.home, _): return "Home"
        }
    }
}

public struct LiveGamepadDiagnosticState: Sendable, Equatable {
    public var pressedButtons: Set<GamepadButtonID> = []
    public var leftStick: StickAxisVector = .init()
    public var rightStick: StickAxisVector = .init()
    public var leftTrigger: Double = 0
    public var rightTrigger: Double = 0
    public var leftCircularity: CircularityAnalyzer = .init()
    public var rightCircularity: CircularityAnalyzer = .init()
    public var pollingRateHz: Double = 0
    public var pollingIntervalMs: Double = 0
    public var lastInputLabel: String = "Press any button or move sticks"
    public var totalEvents: Int = 0

    public init() {}

    public static func sampleActiveState() -> LiveGamepadDiagnosticState {
        var state = LiveGamepadDiagnosticState()
        state.pressedButtons = [.south, .rightShoulder]
        state.leftStick = StickAxisVector(x: 0.64, y: -0.42)
        state.rightStick = StickAxisVector(x: -0.28, y: 0.36)
        state.leftTrigger = 0.24
        state.rightTrigger = 0.82
        state.leftCircularity = CircularityAnalyzer.sampleRealisticTrace(seedOffset: 0.0)
        state.rightCircularity = CircularityAnalyzer.sampleRealisticTrace(seedOffset: 0.3)
        state.pollingRateHz = 250.0
        state.pollingIntervalMs = 4.0
        state.lastInputLabel = "A + RB"
        state.totalEvents = 148
        return state
    }
}

// MARK: - Full Controller Navigation Layer (100% Controllable via Gamepad!)

public enum ControllerNavCommand: String, Sendable, Equatable {
    case moveLeft
    case moveRight
    case moveUp
    case moveDown
    case previousTab
    case nextTab
    case confirm
    case back
    case tune
    case controllers
    case info
}

/// Real-time Apple `GameController.framework` hub powering:
/// 1. Connected hardware discovery (Xbox, DualSense, DualShock 4, Switch Pro, Joy-Con, Generic)
/// 2. Zero-latency UI Navigation layer (D-Pad/Stick repeat, LB/RB tabs, A/B/X/Y actions, auto-adapting glyphs)
/// 3. Live Hardware Tester diagnostics (36-sector circularity error %, true native polling Hz, analog triggers, CoreHaptics rumble)
@MainActor
@Observable
public final class ControllerHubModel {
    public var devices: [ConnectedControllerDevice] = []
    public var selectedDeviceID: String?
    public var isTesterWindowOpen: Bool = false
    public var isControllerNavigating: Bool = false
    public var diagnostics: LiveGamepadDiagnosticState = LiveGamepadDiagnosticState()

    public var onNavCommand: (@MainActor (ControllerNavCommand) -> Void)?
    public var onDeviceConnected: (@MainActor (ConnectedControllerDevice) -> Void)?

    private var activeControllers: [String: GCController] = [:]
    private var lastEventNs: UInt64 = 0
    private var smoothedIntervalMs: Double = 0
    private var stickRepeatTask: Task<Void, Never>?
    private var activeStickDirection: ControllerNavCommand?
    private var isMonitoringHardware = false
    private let logStore: SteaMetalLogStore?

    public init(
        initialDevices: [ConnectedControllerDevice] = [],
        logStore: SteaMetalLogStore? = nil
    ) {
        self.devices = initialDevices
        self.selectedDeviceID = initialDevices.first?.id
        self.logStore = logStore
    }

    public var activeDevice: ConnectedControllerDevice? {
        if let selectedDeviceID, let match = devices.first(where: { $0.id == selectedDeviceID }) {
            return match
        }
        return devices.first
    }

    public var activePromptStyle: ControllerPromptStyle {
        activeDevice?.effectivePromptStyle ?? .xbox
    }

    public func openConfigureTester(for deviceID: String? = nil) {
        if let deviceID {
            selectedDeviceID = deviceID
        } else if selectedDeviceID == nil {
            selectedDeviceID = devices.first?.id
        }
        isTesterWindowOpen = true
    }

    public func closeConfigureTester() {
        isTesterWindowOpen = false
    }

    public func updateDeadzone(for deviceID: String, percent: Int) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        let cur = devices[idx]
        devices[idx] = ConnectedControllerDevice(
            id: cur.id,
            kind: cur.kind,
            name: cur.name,
            connection: cur.connection,
            batteryPercent: cur.batteryPercent,
            supportsHaptics: cur.supportsHaptics,
            deadzonePercent: percent,
            promptStyle: cur.promptStyle,
            vibrationEnabled: cur.vibrationEnabled
        )
    }

    public func updatePromptStyle(for deviceID: String, style: ControllerPromptStyle) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        let cur = devices[idx]
        devices[idx] = ConnectedControllerDevice(
            id: cur.id,
            kind: cur.kind,
            name: cur.name,
            connection: cur.connection,
            batteryPercent: cur.batteryPercent,
            supportsHaptics: cur.supportsHaptics,
            deadzonePercent: cur.deadzonePercent,
            promptStyle: style,
            vibrationEnabled: cur.vibrationEnabled
        )
    }

    public func toggleVibration(for deviceID: String) {
        guard let idx = devices.firstIndex(where: { $0.id == deviceID }) else { return }
        let cur = devices[idx]
        devices[idx] = ConnectedControllerDevice(
            id: cur.id,
            kind: cur.kind,
            name: cur.name,
            connection: cur.connection,
            batteryPercent: cur.batteryPercent,
            supportsHaptics: cur.supportsHaptics,
            deadzonePercent: cur.deadzonePercent,
            promptStyle: cur.promptStyle,
            vibrationEnabled: !cur.vibrationEnabled
        )
    }

    public func resetCircularityTraces() {
        diagnostics.leftCircularity.reset()
        diagnostics.rightCircularity.reset()
    }

    /// Dispatches a navigation command (also directly callable by unit tests and keyboard/UI simulation).
    public func dispatchNav(_ command: ControllerNavCommand) {
        isControllerNavigating = true
        onNavCommand?(command)
        if activeDevice?.vibrationEnabled == true {
            triggerHapticPulse(intensity: 0.28, sharpness: 0.85, duration: 0.035, locality: .default)
        }
    }

    /// Triggers a CoreHaptics vibration test on left handle, right handle, or both motors.
    public func testRumble(leftMotor: Bool, rightMotor: Bool) {
        guard activeDevice?.vibrationEnabled != false else { return }
        if leftMotor {
            triggerHapticPulse(intensity: 0.85, sharpness: 0.25, duration: 0.26, locality: .leftHandle)
        }
        if rightMotor {
            triggerHapticPulse(intensity: 0.65, sharpness: 0.78, duration: 0.22, locality: .rightHandle)
        }
        diagnostics.lastInputLabel = leftMotor && rightMotor ? "Dual Rumble Test" : (leftMotor ? "Left Heavy Motor" : "Right Light Motor")
    }

    /// Starts real macOS `GCController` monitoring (safe in GUI apps; never called during headless snapshots).
    public func startHardwareMonitoring() {
        guard !isMonitoringHardware else { return }
        isMonitoringHardware = true

        NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.syncConnectedControllersFromHardware()
            }
        }

        NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.syncConnectedControllersFromHardware()
            }
        }

        syncConnectedControllersFromHardware()
        GCController.startWirelessControllerDiscovery(completionHandler: nil)
    }

    private func syncConnectedControllersFromHardware() {
        let live = GCController.controllers()
        let liveIDs = Set(live.map { ObjectIdentifier($0).debugDescription })
        for (id, ctrl) in activeControllers where !liveIDs.contains(id) {
            handleHardwareDisconnect(ctrl)
        }
        for ctrl in live {
            let id = ObjectIdentifier(ctrl).debugDescription
            if activeControllers[id] == nil {
                handleHardwareConnect(ctrl)
            }
        }
    }

    private func handleHardwareConnect(_ controller: GCController) {
        let id = ObjectIdentifier(controller).debugDescription
        activeControllers[id] = controller

        let device = Self.classifyDevice(id: id, controller: controller)
        if let idx = devices.firstIndex(where: { $0.id == id }) {
            devices[idx] = device
        } else {
            devices.append(device)
        }
        if selectedDeviceID == nil {
            selectedDeviceID = id
        }

        bindLiveInput(id: id, controller: controller)
        logStore?.append(level: .notice, category: .controller, message: "Connected \(device.name) via \(device.connection.rawValue).")
        onDeviceConnected?(device)
    }

    private func handleHardwareDisconnect(_ controller: GCController) {
        let id = ObjectIdentifier(controller).debugDescription
        activeControllers.removeValue(forKey: id)
        if let removed = devices.first(where: { $0.id == id }) {
            logStore?.append(level: .info, category: .controller, message: "Disconnected \(removed.name).")
        }
        devices.removeAll { $0.id == id }
        if selectedDeviceID == id {
            selectedDeviceID = devices.first?.id
        }
        if devices.isEmpty {
            isTesterWindowOpen = false
        }
    }

    private func bindLiveInput(id: String, controller: GCController) {
        guard let pad = controller.extendedGamepad else { return }

        pad.valueChangedHandler = { [weak self] gamepad, _ in
            let nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW)
            let lx = Double(gamepad.leftThumbstick.xAxis.value)
            let ly = Double(gamepad.leftThumbstick.yAxis.value)
            let rx = Double(gamepad.rightThumbstick.xAxis.value)
            let ry = Double(gamepad.rightThumbstick.yAxis.value)
            let lt = Double(gamepad.leftTrigger.value)
            let rt = Double(gamepad.rightTrigger.value)

            var pressed: Set<GamepadButtonID> = []
            if gamepad.buttonA.isPressed { pressed.insert(.south) }
            if gamepad.buttonB.isPressed { pressed.insert(.east) }
            if gamepad.buttonX.isPressed { pressed.insert(.west) }
            if gamepad.buttonY.isPressed { pressed.insert(.north) }
            if gamepad.dpad.up.isPressed { pressed.insert(.dpadUp) }
            if gamepad.dpad.down.isPressed { pressed.insert(.dpadDown) }
            if gamepad.dpad.left.isPressed { pressed.insert(.dpadLeft) }
            if gamepad.dpad.right.isPressed { pressed.insert(.dpadRight) }
            if gamepad.leftShoulder.isPressed { pressed.insert(.leftShoulder) }
            if gamepad.rightShoulder.isPressed { pressed.insert(.rightShoulder) }
            if gamepad.leftThumbstickButton?.isPressed == true { pressed.insert(.leftThumbstickButton) }
            if gamepad.rightThumbstickButton?.isPressed == true { pressed.insert(.rightThumbstickButton) }
            if gamepad.buttonMenu.isPressed { pressed.insert(.menu) }
            if gamepad.buttonOptions?.isPressed == true { pressed.insert(.options) }
            if gamepad.buttonHome?.isPressed == true { pressed.insert(.home) }

            let finalPressed = pressed
            Task { @MainActor [weak self] in
                self?.ingestLiveFrame(
                    deviceID: id,
                    timestampNs: nowNs,
                    pressed: finalPressed,
                    leftStick: StickAxisVector(x: lx, y: ly),
                    rightStick: StickAxisVector(x: rx, y: ry),
                    leftTrigger: lt,
                    rightTrigger: rt
                )
            }
        }
    }

    public func ingestLiveFrame(
        deviceID: String,
        timestampNs: UInt64,
        pressed: Set<GamepadButtonID>,
        leftStick: StickAxisVector,
        rightStick: StickAxisVector,
        leftTrigger: Double,
        rightTrigger: Double
    ) {
        let prevPressed = diagnostics.pressedButtons
        let newlyPressed = pressed.subtracting(prevPressed)

        if lastEventNs > 0 && timestampNs > lastEventNs {
            let dtMs = Double(timestampNs - lastEventNs) / 1_000_000.0
            if dtMs >= 0.4 && dtMs <= 120.0 {
                smoothedIntervalMs = smoothedIntervalMs == 0 ? dtMs : (smoothedIntervalMs * 0.85 + dtMs * 0.15)
                diagnostics.pollingIntervalMs = smoothedIntervalMs
                diagnostics.pollingRateHz = min(1000.0, 1000.0 / max(0.5, smoothedIntervalMs))
            }
        }
        lastEventNs = timestampNs

        diagnostics.pressedButtons = pressed
        diagnostics.leftStick = leftStick
        diagnostics.rightStick = rightStick
        diagnostics.leftTrigger = leftTrigger
        diagnostics.rightTrigger = rightTrigger
        diagnostics.leftCircularity.record(leftStick)
        diagnostics.rightCircularity.record(rightStick)
        diagnostics.totalEvents &+= 1

        let style = activePromptStyle
        if !newlyPressed.isEmpty {
            let names = newlyPressed.sorted(by: { $0.rawValue < $1.rawValue }).map { $0.glyphLabel(for: style) }
            diagnostics.lastInputLabel = names.joined(separator: " + ")
        }

        // Route buttons into full Controller UI Navigation unless the live hardware tester is capturing inputs
        guard !isTesterWindowOpen else { return }

        if newlyPressed.contains(.dpadLeft) { dispatchNav(.moveLeft) }
        if newlyPressed.contains(.dpadRight) { dispatchNav(.moveRight) }
        if newlyPressed.contains(.dpadUp) { dispatchNav(.moveUp) }
        if newlyPressed.contains(.dpadDown) { dispatchNav(.moveDown) }
        if newlyPressed.contains(.leftShoulder) { dispatchNav(.previousTab) }
        if newlyPressed.contains(.rightShoulder) { dispatchNav(.nextTab) }
        if newlyPressed.contains(.south) { dispatchNav(.confirm) }
        if newlyPressed.contains(.east) { dispatchNav(.back) }
        if newlyPressed.contains(.west) { dispatchNav(.tune) }
        if newlyPressed.contains(.north) { dispatchNav(.controllers) }
        if newlyPressed.contains(.menu) { dispatchNav(.info) }

        handleAnalogStickNavigation(leftStick: leftStick, deviceID: deviceID)
    }

    private func handleAnalogStickNavigation(leftStick: StickAxisVector, deviceID: String) {
        let deadzone = max(0.38, Double(devices.first(where: { $0.id == deviceID })?.deadzonePercent ?? 8) / 100.0 + 0.35)
        let dir: ControllerNavCommand?
        if abs(leftStick.x) >= abs(leftStick.y) {
            if leftStick.x <= -deadzone { dir = .moveLeft }
            else if leftStick.x >= deadzone { dir = .moveRight }
            else { dir = nil }
        } else {
            if leftStick.y >= deadzone { dir = .moveUp }
            else if leftStick.y <= -deadzone { dir = .moveDown }
            else { dir = nil }
        }

        guard dir != activeStickDirection else { return }
        activeStickDirection = dir
        stickRepeatTask?.cancel()
        stickRepeatTask = nil

        guard let dir else { return }
        dispatchNav(dir)
        stickRepeatTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(320))
            while !Task.isCancelled {
                guard let self, self.activeStickDirection == dir, !self.isTesterWindowOpen else { return }
                self.dispatchNav(dir)
                try? await Task.sleep(for: .milliseconds(110))
            }
        }
    }

    private func triggerHapticPulse(intensity: Float, sharpness: Float, duration: TimeInterval, locality: GCHapticsLocality) {
        guard let id = activeDevice?.id,
              let controller = activeControllers[id],
              let haptics = controller.haptics,
              let engine = haptics.createEngine(withLocality: locality) else {
            return
        }
        do {
            try engine.start()
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                ],
                relativeTime: 0,
                duration: duration
            )
            let pattern = try CHHapticPattern(events: [event], parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: 0)
            Task {
                try? await Task.sleep(for: .milliseconds(Int((duration + 0.08) * 1000)))
                try? await engine.stop()
            }
        } catch {
            // Silently ignore unsupported haptic localities
        }
    }

    public static func classifyHardwareKind(vendorName: String?, productCategory: String) -> HardwareControllerKind {
        let combined = "\(vendorName ?? "") \(productCategory)".lowercased()
        if combined.contains("dualsense") { return .dualsense }
        if combined.contains("dualshock") || combined.contains("ps4") { return .ds4 }
        if combined.contains("joy-con") || combined.contains("joycon") { return .joycon }
        if combined.contains("pro controller") || combined.contains("switch") || combined.contains("nintendo") { return .switchPro }
        if combined.contains("xbox") { return .xbox }
        return .generic
    }

    private static func classifyDevice(id: String, controller: GCController) -> ConnectedControllerDevice {
        let kind = classifyHardwareKind(vendorName: controller.vendorName, productCategory: controller.productCategory)
        let isWired = (controller.battery == nil) || (controller.battery?.batteryState == .charging && controller.battery?.batteryLevel == 1.0 && controller.isAttachedToDevice)
        let conn: ControllerConnectionType = isWired ? .usbC : .bluetooth
        let batteryPct: Int? = isWired ? nil : controller.battery.map { Int(($0.batteryLevel * 100.0).rounded()) }
        return ConnectedControllerDevice(
            id: id,
            kind: kind,
            name: kind.displayName,
            connection: conn,
            batteryPercent: batteryPct,
            supportsHaptics: controller.haptics != nil
        )
    }
}
