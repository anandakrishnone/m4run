import SwiftUI
import SteaMetalCore

@main
struct SteaMetalDesktopApp: App {
    @State private var model = AppFlowModel(initialBeat: .splash)

    var body: some Scene {
        WindowGroup("SteaMetal") {
            RootFlowView(model: model)
                .frame(minWidth: 960, idealWidth: 1180, minHeight: 680, idealHeight: 760)
                .onAppear {
                    model.startBackgroundServices()
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1180, height: 760)
        .commands {
            CommandMenu("SteaMetal") {
                Button("Toggle Dark / Light") {
                    model.toggleAppearance()
                }
                .keyboardShortcut("l", modifiers: [.command, .shift])

                Button("Replay First Launch") {
                    model.replayFromWelcome()
                }
                .keyboardShortcut("r", modifiers: [.command])

                Button("Open Home Carousel") {
                    model.openHome()
                }
                .keyboardShortcut("h", modifiers: [.command, .shift])

                Button("Simulate Wrong Credentials") {
                    if model.beat != .signIn {
                        model.beginParallelSignIn()
                    }
                    model.triggerInvalidCredentials()
                }
                .keyboardShortcut("e", modifiers: [.command, .shift])
            }
        }
    }
}
