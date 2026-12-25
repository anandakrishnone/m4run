import AppKit
import SwiftUI

@main
struct M4RunApp: App {
    @StateObject private var runner = RunnerService()

    var body: some Scene {
        WindowGroup("m4run") {
            ContentView(runner: runner)
        }
        .windowStyle(.titleBar)
        .defaultSize(width: 1120, height: 760)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}
