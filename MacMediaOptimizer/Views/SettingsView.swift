import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    @State private var compressionPreset: CompressionPreset = AppSettings.compressionPreset
    @State private var saveMode: SaveMode = AppSettings.saveMode
    @State private var hotFolderEnabled: Bool = AppSettings.hotFolderEnabled
    @State private var watchFolderPaths: [String] = AppSettings.watchFolderPaths
    @State private var maximumCompressionVideoMode: Bool = AppSettings.maximumCompressionVideoMode
    @State private var shelfModifierKey: ShelfModifierKey = AppSettings.shelfModifierKey
    @State private var shelfScreenCorner: ShelfScreenCorner = AppSettings.shelfScreenCorner
    @State private var shelfAutoDismissSeconds: Int = AppSettings.shelfAutoDismissSeconds
    @State private var launchAtLoginEnabled: Bool = AppSettings.launchAtLoginEnabled
    @State private var launchAtLoginError: String?
    @State private var toolPaths: [ExternalTool: String] = AppSettings.toolPaths
    @State private var processingPipelines: [ProcessingPipeline] = AppSettings.processingPipelines
    @State private var shelfLayoutPreset: ShelfLayoutPreset = AppSettings.shelfLayoutPreset
    @State private var shelfProcessSlots: [ShelfProcessSlot] = AppSettings.shelfProcessSlots

    private var allToolsInstalled: Bool {
        ToolDependencyManager.allToolsInstalled(configuredPaths: toolPaths)
    }

    var body: some View {
        TabView {
            generalPane
                .tabItem {
                    Label(SettingsPane.general.title, systemImage: SettingsPane.general.icon)
                }

            optimizationPane
                .tabItem {
                    Label(
                        SettingsPane.optimization.title, systemImage: SettingsPane.optimization.icon
                    )
                }

            shelfPane
                .tabItem {
                    Label(SettingsPane.shelf.title, systemImage: SettingsPane.shelf.icon)
                }

            pipelinesPane
                .tabItem {
                    Label(SettingsPane.pipelines.title, systemImage: SettingsPane.pipelines.icon)
                }

            foldersPane
                .tabItem {
                    Label(SettingsPane.folders.title, systemImage: SettingsPane.folders.icon)
                }

            dependenciesPane
                .tabItem {
                    Label(
                        SettingsPane.dependencies.title, systemImage: SettingsPane.dependencies.icon
                    )
                }
        }
        .frame(minWidth: 680, minHeight: 480)
        .onChange(of: compressionPreset) { _, value in AppSettings.compressionPreset = value }
        .onChange(of: saveMode) { _, value in AppSettings.saveMode = value }
        .onChange(of: hotFolderEnabled) { _, value in
            AppSettings.hotFolderEnabled = value
            appState.configureHotFolder()
        }
        .onChange(of: maximumCompressionVideoMode) { _, value in
            AppSettings.maximumCompressionVideoMode = value
        }
        .onChange(of: shelfModifierKey) { _, value in
            AppSettings.shelfModifierKey = value
        }
        .onChange(of: shelfScreenCorner) { _, value in
            AppSettings.shelfScreenCorner = value
            appState.shelfController.repositionIfVisible()
            appState.jobTilesController.repositionIfVisible()
        }
        .onChange(of: shelfAutoDismissSeconds) { _, value in
            AppSettings.shelfAutoDismissSeconds = value
        }
        .onChange(of: launchAtLoginEnabled) { _, value in
            AppSettings.launchAtLoginEnabled = value
            do {
                try LaunchAtLoginManager.setEnabled(value)
                launchAtLoginError = nil
            } catch {
                launchAtLoginError = error.localizedDescription
                launchAtLoginEnabled = LaunchAtLoginManager.isEnabled
            }
        }
        .onChange(of: toolPaths) { _, value in
            for (tool, path) in value {
                AppSettings.setToolPath(path, for: tool)
            }
        }
        .onChange(of: processingPipelines) { _, value in
            AppSettings.processingPipelines = value
            shelfProcessSlots = AppSettings.shelfProcessSlots
        }
        .onChange(of: shelfLayoutPreset) { _, value in
            AppSettings.shelfLayoutPreset = value
            shelfProcessSlots = AppSettings.shelfProcessSlots
            appState.shelfController.refreshLayoutIfVisible()
            appState.jobTilesController.repositionIfVisible()
        }
        .onChange(of: shelfProcessSlots) { _, value in
            AppSettings.shelfProcessSlots = value
        }
    }

    // MARK: - General

    private var generalPane: some View {
        Form {
            Section {
                Toggle("Launch at login", isOn: $launchAtLoginEnabled)
                if let launchAtLoginError {
                    Text(launchAtLoginError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } header: {
                settingsHeader("Startup", icon: "power")
            }

            Section {
                SettingsStatsView(summary: appState.statsStore.summary())
            } header: {
                settingsHeader("Statistics", icon: "chart.bar")
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    // MARK: - Optimization

    private var optimizationPane: some View {
        Form {
            Section {
                Picker("Quality preset", selection: $compressionPreset) {
                    ForEach(CompressionPreset.allCases) { preset in
                        Text(preset.displayName).tag(preset)
                    }
                }
                Text(compressionPreset.detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle(
                    "Maximum compression video mode (SVT-AV1 via FFmpeg)",
                    isOn: $maximumCompressionVideoMode)
            } header: {
                settingsHeader("Compression", icon: "dial.low")
            }

            Section {
                Picker("Save mode", selection: $saveMode) {
                    ForEach(SaveMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
            } header: {
                settingsHeader("Output", icon: "square.and.arrow.down")
            }

            Section {
                LabeledContent("Lifetime space saved") {
                    Text(
                        ByteCountFormatting.string(
                            for: appState.statsStore.summary().totalBytesSaved))
                }
                LabeledContent("Files processed") {
                    Text("\(appState.statsStore.summary().totalFilesProcessed)")
                }
            } header: {
                settingsHeader("Quick stats", icon: "chart.bar")
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    // MARK: - Shelf

    private var shelfPane: some View {
        Form {
            Section {
                Text(
                    "The shelf appears while dragging files. Choose a modifier key to require while dragging, or disable it to show the shelf for every drag."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                Picker("Modifier key", selection: $shelfModifierKey) {
                    ForEach(ShelfModifierKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }

                Picker("Screen corner", selection: $shelfScreenCorner) {
                    ForEach(ShelfScreenCorner.allCases) { corner in
                        Text(corner.displayName).tag(corner)
                    }
                }

                Picker("Keep files on shelf", selection: $shelfAutoDismissSeconds) {
                    ForEach(ShelfAutoDismissDuration.allCases) { duration in
                        Text(duration.displayName).tag(duration.rawValue)
                    }
                }
            } header: {
                settingsHeader("Drop shelf", icon: "tray.and.arrow.down")
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    private var pipelinesPane: some View {
        PipelinesSettingsPane(
            processingPipelines: $processingPipelines,
            shelfLayoutPreset: $shelfLayoutPreset,
            shelfProcessSlots: $shelfProcessSlots
        )
    }

    // MARK: - Folders

    private var foldersPane: some View {
        Form {
            Section {
                Toggle("Watch folders for new files", isOn: $hotFolderEnabled)

                if watchFolderPaths.isEmpty {
                    Text("No folders selected.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(watchFolderPaths, id: \.self) { path in
                        HStack(spacing: 8) {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.secondary)
                            Text(PathDisplayFormatting.displayPath(for: path))
                                .font(.caption.monospaced())
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 8)
                            Button(role: .destructive) {
                                removeWatchFolder(path: path)
                            } label: {
                                Image(systemName: "minus.circle.fill")
                            }
                            .buttonStyle(.plain)
                            .help("Remove folder")
                        }
                    }
                }

                Button("Add folder…") {
                    chooseWatchFolder()
                }
            } header: {
                settingsHeader("Watch folders", icon: "folder.badge.gearshape")
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    // MARK: - Dependencies

    private var dependenciesPane: some View {
        Form {
            Section {
                if allToolsInstalled {
                    dependenciesSuccessBanner
                } else {
                    dependenciesInstallPrompt
                }
            } header: {
                settingsHeader("Homebrew tools", icon: "checkmark.seal")
            }

            Section {
                ForEach(ExternalTool.allCases) { tool in
                    dependencyRow(for: tool)
                }
            } header: {
                settingsHeader("Tool paths", icon: "terminal")
            } footer: {
                if appState.toolInstaller.isInstalling {
                    installLogView
                } else if let error = appState.toolInstaller.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .padding(24)
    }

    private var dependenciesSuccessBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 4) {
                Text("All tools installed")
                    .font(.headline)
                Text(
                    "libvips, FFmpeg, Ghostscript, Gifsicle, and QPDF are available. You're ready to optimize every supported file type."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("All Homebrew tools are installed and ready.")
    }

    @ViewBuilder
    private var dependenciesInstallPrompt: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Install missing optimization tools with one click via Homebrew.")
                .font(.caption)
                .foregroundStyle(.secondary)

            let missing = ToolDependencyManager.missingTools(configuredPaths: toolPaths)
            if !missing.isEmpty {
                Text("Missing: \(missing.map(\.displayName).joined(separator: ", "))")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Button(
                appState.toolInstaller.isInstalling
                    ? "Installing…" : "Install missing tools via Homebrew"
            ) {
                appState.toolInstaller.installRecommendedMissing(configuredPaths: toolPaths)
            }
            .disabled(appState.toolInstaller.isInstalling)
        }
    }

    private var installLogView: some View {
        ScrollView {
            Text(appState.toolInstaller.logLines.suffix(12).joined(separator: "\n"))
                .font(.caption.monospaced())
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: 100)
    }

    @ViewBuilder
    private func settingsHeader(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
    }

    @ViewBuilder
    private func dependencyRow(for tool: ExternalTool) -> some View {
        let status = ToolDependencyManager.status(for: tool, configuredPath: toolPaths[tool] ?? "")
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(tool.displayName)
                Spacer()
                Image(
                    systemName: status.isInstalled
                        ? "checkmark.circle.fill" : "exclamationmark.circle"
                )
                .foregroundStyle(status.isInstalled ? .green : .orange)
            }
            TextField("Path (optional)", text: binding(for: tool))
                .font(.caption.monospaced())
            if let path = status.resolvedPath {
                Text(PathDisplayFormatting.displayPath(for: path))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func binding(for tool: ExternalTool) -> Binding<String> {
        Binding(
            get: { toolPaths[tool] ?? "" },
            set: { toolPaths[tool] = $0 }
        )
    }

    private func chooseWatchFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        appState.addWatchFolder(url: url)
        watchFolderPaths = AppSettings.watchFolderPaths
    }

    private func removeWatchFolder(path: String) {
        appState.removeWatchFolder(path: path)
        watchFolderPaths = AppSettings.watchFolderPaths
    }
}
