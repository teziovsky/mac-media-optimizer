import SwiftUI

struct RootView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        MainDropView()
            .environmentObject(appState)
    }
}
