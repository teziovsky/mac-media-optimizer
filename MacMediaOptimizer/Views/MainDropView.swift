import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct MainDropView: View {
    @EnvironmentObject private var appState: AppState
    @State private var isTargeted = false

    var body: some View {
        VStack(spacing: 20) {
            StatsHeaderView(summary: appState.statsStore.summary())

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
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Text(AppBranding.appName)
                    .font(.headline)
            }
        }
    }

    private var dropZone: some View {
        VStack(spacing: 12) {
            Image(systemName: "arrow.down.doc.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
                .symbolEffect(.bounce, value: isTargeted)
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
        .scaleEffect(isTargeted ? 1.02 : 1)
        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: isTargeted)
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isTargeted ? Color.accentColor : Color.clear, lineWidth: 3)
                .animation(.easeInOut(duration: 0.2), value: isTargeted)
        }
        .onDrop(of: AppState.supportedDropTypes, isTargeted: $isTargeted) { providers in
            appState.handleDrop(providers: providers)
            return true
        }
    }
}
