import AppKit
import SwiftUI

@MainActor
final class DropShelfPanelController: ObservableObject {
    @Published private(set) var isVisible = false
    private(set) var isAutoShown = false

    private var panel: NSPanel?
    private weak var appState: AppState?

    func configure(appState: AppState) {
        self.appState = appState
    }

    func toggleManual() {
        if isVisible, !isAutoShown {
            hide()
        } else {
            show(autoShown: false)
        }
    }

    func show(autoShown: Bool) {
        if panel == nil {
            panel = makePanel()
        }
        positionPanel()
        panel?.orderFrontRegardless()
        isVisible = true
        isAutoShown = autoShown
    }

    func hide() {
        panel?.orderOut(nil)
        isVisible = false
        isAutoShown = false
    }

    func repositionIfVisible() {
        guard isVisible else { return }
        positionPanel()
        panel?.orderFrontRegardless()
    }

    private func positionPanel() {
        guard let panel else { return }
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }

        let margin: CGFloat = 24
        let visibleFrame = screen.visibleFrame
        var origin = panel.frame.origin

        switch AppSettings.shelfScreenCorner {
        case .bottomRight:
            origin.x = visibleFrame.maxX - panel.frame.width - margin
            origin.y = visibleFrame.minY + margin
        case .bottomLeft:
            origin.x = visibleFrame.minX + margin
            origin.y = visibleFrame.minY + margin
        case .topRight:
            origin.x = visibleFrame.maxX - panel.frame.width - margin
            origin.y = visibleFrame.maxY - panel.frame.height - margin
        case .topLeft:
            origin.x = visibleFrame.minX + margin
            origin.y = visibleFrame.maxY - panel.frame.height - margin
        }

        panel.setFrameOrigin(origin)
    }

    private func makePanel() -> NSPanel {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 140),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .hudWindow],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isFloatingPanel = true
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isMovableByWindowBackground = true
        panel.backgroundColor = .clear
        panel.hasShadow = true

        if let appState {
            panel.contentView = NSHostingView(
                rootView: DropShelfContentView()
                    .environmentObject(appState)
            )
        }

        return panel
    }
}

private struct DropShelfContentView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.title2)
            Text(AppBranding.shelfHint)
                .font(.headline)
            Text("PNG · JPEG · MP4 · PDF · GIF")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, interactive: true)
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isTargeted ? Color.accentColor : Color.clear, lineWidth: 2)
        }
        .padding(8)
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            appState.handleDrop(providers: providers)
            return true
        }
    }
}
