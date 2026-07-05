import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MainDropView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 20) {
            StatsHeaderView(bytesSaved: appState.coordinator.lifetimeBytesSaved)

            dropZone

            JobQueueView(
                jobs: appState.coordinator.jobs,
                isProcessing: appState.coordinator.isProcessing,
                queueProgress: appState.coordinator.queueProgress,
                hasFinishedJobs: appState.coordinator.hasFinishedJobs,
                onClearFinished: { appState.coordinator.clearFinished() },
                onCancel: { appState.coordinator.cancelAll() }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var dropZone: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            Text(AppBranding.dropHint)
                .font(.title3.weight(.semibold))
            Text(AppBranding.tagline)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 120, idealHeight: 160, maxHeight: 200)
        .padding(20)
        .liquidGlassCard(cornerRadius: 20, interactive: true)
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isTargeted ? Color.accentColor : Color.clear, lineWidth: 3)
        }
        .onDrop(of: [.fileURL], isTargeted: $isTargeted) { providers in
            appState.handleDrop(providers: providers)
            return true
        }
    }
}

struct StatsHeaderView: View {
    let bytesSaved: Int64

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(AppBranding.appName)
                    .font(.system(size: 28, weight: .bold))
                Text("Lifetime space saved: \(ByteCountFormatting.string(for: bytesSaved))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }
}
