import Foundation

@MainActor
final class ToolInstaller: ObservableObject {
    @Published private(set) var isInstalling = false
    @Published private(set) var logLines: [String] = []
    @Published private(set) var errorMessage: String?

    func install(tools: [ExternalTool]) {
        guard !isInstalling else { return }
        guard let brewURL = ToolDependencyManager.brewExecutableURL() else {
            errorMessage = "Homebrew was not found. Install Homebrew from brew.sh, then try again."
            return
        }

        isInstalling = true
        logLines = []
        errorMessage = nil

        Task {
            defer { isInstalling = false }
            do {
                try await CLIProcessRunner.runStreaming(
                    executable: brewURL,
                    arguments: ToolDependencyManager.brewInstallArguments(for: tools)
                ) { line in
                    Task { @MainActor in
                        self.logLines.append(line)
                        if self.logLines.count > 200 {
                            self.logLines.removeFirst(self.logLines.count - 200)
                        }
                    }
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func installRecommendedMissing(configuredPaths: [ExternalTool: String]) {
        let missing = ExternalTool.allCases.filter { tool in
            ToolDependencyManager.resolve(tool: tool, configuredPath: configuredPaths[tool] ?? "") == nil
        }
        guard !missing.isEmpty else { return }
        install(tools: missing)
    }
}
