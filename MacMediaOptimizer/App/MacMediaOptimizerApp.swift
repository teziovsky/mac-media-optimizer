import AppKit
import SwiftUI

@main
struct MacMediaOptimizerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    var body: some Scene {
        Settings {
            SettingsView()
                .environmentObject(appState)
        }
        .commands {
            CommandGroup(replacing: .newItem) {}
            CommandGroup(after: .appSettings) {
                Button(appState.coordinator.isPaused ? "Resume Queue" : "Pause Queue") {
                    appState.coordinator.togglePause()
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])
            }
        }

        MenuBarExtra(AppBranding.appName, systemImage: AppBranding.menuBarIcon) {
            MenuBarContentView()
                .environmentObject(appState)
        }
    }
}

private struct MenuBarContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        MenuBarStatsSection(summary: appState.statsStore.summary())

        Divider()

        Button(appState.coordinator.isPaused ? "Resume Queue" : "Pause Queue") {
            appState.coordinator.togglePause()
        }

        Button("Cancel All Jobs") {
            appState.coordinator.cancelAll()
        }
        .disabled(!appState.coordinator.hasCancellableJobs)

        Divider()

        Button("Settings…") {
            NSApp.setActivationPolicy(.regular)
            NSApp.activate(ignoringOtherApps: true)
            openSettings()
        }

        Button("Quit") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
