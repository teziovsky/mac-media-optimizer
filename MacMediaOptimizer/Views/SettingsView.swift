import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var appState: AppState

    @State private var selection: SettingsPane? = .optimization
    @State private var compressionPreset: CompressionPreset = AppSettings.compressionPreset
    @State private var saveMode: SaveMode = AppSettings.saveMode
    @State private var hotFolderEnabled: Bool = AppSettings.hotFolderEnabled
    @State private var hotFolderPath: String = AppSettings.hotFolderPath ?? ""
    @State private var maximumCompressionVideoMode: Bool = AppSettings.maximumCompressionVideoMode
    @State private var shelfRequireModifier: Bool = AppSettings.shelfRequireModifier
    @State private var shelfModifierKey: ShelfModifierKey = AppSettings.shelfModifierKey
    @State private var shelfScreenCorner: ShelfScreenCorner = AppSettings.shelfScreenCorner
    @State private var toolPaths: [ExternalTool: String] = AppSettings.toolPaths

    private var allToolsInstalled: Bool {
        ToolDependencyManager.allToolsInstalled(configuredPaths: toolPaths)
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                ForEach(SettingsPane.allCases) { pane in
                    Label(pane.title, systemImage: pane.icon)
                        .tag(pane)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200)
        } detail: {
            Group {
                switch selection ?? .optimization {
                case .optimization:
                    optimizationPane
                case .workflow:
                    workflowPane
                case .dependencies:
                    dependenciesPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(24)
        }
        .frame(minWidth: 680, minHeight: 480)
        .onAppear {
            if selection == nil {
                selection = .optimization
            }
        }
        .onChange(of: compressionPreset) { _, value in AppSettings.compressionPreset = value }
        .onChange(of: saveMode) { _, value in AppSettings.saveMode = value }
        .onChange(of: hotFolderEnabled) { _, value in
            AppSettings.hotFolderEnabled = value
            appState.configureHotFolder()
        }
        .onChange(of: maximumCompressionVideoMode) { _, value in
            AppSettings.maximumCompressionVideoMode = value
        }
        .onChange(of: shelfRequireModifier) { _, value in
            AppSettings.shelfRequireModifier = value
        }
        .onChange(of: shelfModifierKey) { _, value in
            AppSettings.shelfModifierKey = value
        }
        .onChange(of: shelfScreenCorner) { _, value in
            AppSettings.shelfScreenCorner = value
            appState.shelfController.repositionIfVisible()
        }
        .onChange(of: toolPaths) { _, value in
            for (tool, path) in value {
                AppSettings.setToolPath(path, for: tool)
            }
        }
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

                Toggle("Maximum compression video mode (SVT-AV1 via FFmpeg)", isOn: $maximumCompressionVideoMode)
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
                    Text(ByteCountFormatting.string(for: AppSettings.lifetimeBytesSaved))
                }
            } header: {
                settingsHeader("Statistics", icon: "chart.bar")
            }
        }
        .formStyle(.grouped)
        .navigationTitle(SettingsPane.optimization.title)
    }

    // MARK: - Workflow

    private var workflowPane: some View {
        Form {
            Section {
                Text("The shelf appears while dragging files when the chosen modifier key is held.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Toggle("Require modifier key", isOn: $shelfRequireModifier)

                Picker("Modifier key", selection: $shelfModifierKey) {
                    ForEach(ShelfModifierKey.allCases) { key in
                        Text(key.displayName).tag(key)
                    }
                }
                .disabled(!shelfRequireModifier)

                Picker("Screen corner", selection: $shelfScreenCorner) {
                    ForEach(ShelfScreenCorner.allCases) { corner in
                        Text(corner.displayName).tag(corner)
                    }
                }
            } header: {
                settingsHeader("Drop shelf", icon: "tray.and.arrow.down")
            }

            Section {
                Toggle("Watch folder for new files", isOn: $hotFolderEnabled)
                HStack {
                    TextField("Folder", text: $hotFolderPath)
                        .disabled(true)
                    Button("Choose…") { chooseHotFolder() }
                }
            } header: {
                settingsHeader("Hot folder", icon: "folder.badge.gearshape")
            }
        }
        .formStyle(.grouped)
        .navigationTitle(SettingsPane.workflow.title)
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
        .navigationTitle(SettingsPane.dependencies.title)
    }

    private var dependenciesSuccessBanner: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 4) {
                Text("All tools installed")
                    .font(.headline)
                Text("libvips, FFmpeg, Ghostscript, Gifsicle, and QPDF are available. You're ready to optimize every supported file type.")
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

            Button(appState.toolInstaller.isInstalling ? "Installing…" : "Install missing tools via Homebrew") {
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
                Image(systemName: status.isInstalled ? "checkmark.circle.fill" : "exclamationmark.circle")
                    .foregroundStyle(status.isInstalled ? .green : .orange)
            }
            TextField("Path (optional)", text: binding(for: tool))
                .font(.caption.monospaced())
            if let path = status.resolvedPath {
                Text(path)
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

    private func chooseHotFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Choose"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        hotFolderPath = url.path
        appState.setHotFolder(url: url)
    }
}
