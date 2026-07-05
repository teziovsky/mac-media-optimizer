import XCTest
@testable import MacMediaOptimizer

final class ToolDependencyManagerTests: XCTestCase {
    func testAllToolsInstalledMatchesMissingTools() {
        let paths = Dictionary(uniqueKeysWithValues: ExternalTool.allCases.map { ($0, "") })
        let missing = ToolDependencyManager.missingTools(configuredPaths: paths)
        let allInstalled = ToolDependencyManager.allToolsInstalled(configuredPaths: paths)

        XCTAssertEqual(allInstalled, missing.isEmpty)
    }

    func testAllToolsInstalledWhenEveryToolResolvable() throws {
        var paths: [ExternalTool: String] = [:]
        for tool in ExternalTool.allCases {
            if let url = ToolDependencyManager.resolve(tool: tool, configuredPath: "") {
                paths[tool] = url.path
            }
        }
        guard paths.count == ExternalTool.allCases.count else {
            throw XCTSkip("Homebrew tools not available in this environment")
        }
        XCTAssertTrue(ToolDependencyManager.allToolsInstalled(configuredPaths: paths))
        XCTAssertTrue(ToolDependencyManager.missingTools(configuredPaths: paths).isEmpty)
    }
}
