import AppKit
import SwiftUI

@main
struct MacMediaOptimizerApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(appState)
                .frame(minWidth: 720, minHeight: 640)
                .task {
                    appState.bootstrap()
                }
        }
        .windowStyle(.automatic)
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appSettings) {
                Button(appState.shelfController.isVisible ? "Hide Drop Shelf" : "Show Drop Shelf") {
                    appState.toggleShelf()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])

                Button(appState.coordinator.isPaused ? "Resume Queue" : "Pause Queue") {
                    appState.coordinator.togglePause()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            }
        }

        Settings {
            SettingsView()
                .environmentObject(appState)
        }

        MenuBarExtra(AppBranding.appName, systemImage: "arrow.down.circle.fill") {
            Button("Open Main Window") {
                NSApp.activate(ignoringOtherApps: true)
                for window in NSApp.windows where window.canBecomeMain {
                    window.makeKeyAndOrderFront(nil)
                    break
                }
            }

            Button(appState.shelfController.isVisible ? "Hide Drop Shelf" : "Show Drop Shelf") {
                appState.toggleShelf()
            }

            Divider()

            Button(appState.coordinator.isPaused ? "Resume Queue" : "Pause Queue") {
                appState.coordinator.togglePause()
            }

            Button("Cancel All Jobs") {
                appState.coordinator.cancelAll()
            }
            .disabled(!appState.coordinator.isProcessing)

            Divider()

            Button("Settings…") {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }

            Button("Quit") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
