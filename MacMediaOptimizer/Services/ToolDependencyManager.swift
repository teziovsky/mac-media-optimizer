import Foundation

enum ExternalTool: String, CaseIterable, Identifiable, Sendable {
    case vips
    case ffmpeg
    case ghostscript
    case gifsicle
    case qpdf

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vips: return "libvips (vips)"
        case .ffmpeg: return "FFmpeg"
        case .ghostscript: return "Ghostscript"
        case .gifsicle: return "Gifsicle"
        case .qpdf: return "QPDF"
        }
    }

    var brewPackage: String {
        switch self {
        case .vips: return "vips"
        case .ffmpeg: return "ffmpeg"
        case .ghostscript: return "ghostscript"
        case .gifsicle: return "gifsicle"
        case .qpdf: return "qpdf"
        }
    }

    var executableNames: [String] {
        switch self {
        case .vips: return ["vips"]
        case .ffmpeg: return ["ffmpeg"]
        case .ghostscript: return ["gs", "gs-noX11"]
        case .gifsicle: return ["gifsicle"]
        case .qpdf: return ["qpdf"]
        }
    }

    var requiredFor: Set<SupportedMediaKind> {
        switch self {
        case .vips: return [.image]
        case .ffmpeg: return [.video]
        case .ghostscript: return [.pdf]
        case .gifsicle: return [.gif]
        case .qpdf: return [.pdf]
        }
    }

    var isOptional: Bool {
        self == .qpdf || self == .ffmpeg || self == .vips
    }
}

struct ToolInstallationStatus: Equatable, Sendable {
    var tool: ExternalTool
    var isInstalled: Bool
    var resolvedPath: String?
}

enum ToolDependencyManager {
    static let searchPaths: [String] = [
        "/opt/homebrew/bin",
        "/usr/local/bin",
        "/opt/local/bin"
    ]

    static func resolve(tool: ExternalTool, configuredPath: String) -> URL? {
        if !configuredPath.isEmpty {
            let url = URL(fileURLWithPath: configuredPath)
            if FileManager.default.isExecutableFile(atPath: url.path) {
                return url
            }
        }

        for name in tool.executableNames {
            for base in searchPaths {
                let candidate = URL(fileURLWithPath: base).appendingPathComponent(name)
                if FileManager.default.isExecutableFile(atPath: candidate.path) {
                    return candidate
                }
            }
        }
        return nil
    }

    static func status(for tool: ExternalTool, configuredPath: String) -> ToolInstallationStatus {
        let url = resolve(tool: tool, configuredPath: configuredPath)
        return ToolInstallationStatus(
            tool: tool,
            isInstalled: url != nil,
            resolvedPath: url?.path
        )
    }

    static func allStatuses(configuredPaths: [ExternalTool: String]) -> [ToolInstallationStatus] {
        ExternalTool.allCases.map { tool in
            status(for: tool, configuredPath: configuredPaths[tool] ?? "")
        }
    }

    static func missingTools(configuredPaths: [ExternalTool: String]) -> [ExternalTool] {
        ExternalTool.allCases.filter { tool in
            resolve(tool: tool, configuredPath: configuredPaths[tool] ?? "") == nil
        }
    }

    static func allToolsInstalled(configuredPaths: [ExternalTool: String]) -> Bool {
        missingTools(configuredPaths: configuredPaths).isEmpty
    }

    static func brewExecutableURL() -> URL? {
        let candidates = [
            "/opt/homebrew/bin/brew",
            "/usr/local/bin/brew"
        ]
        return candidates
            .map { URL(fileURLWithPath: $0) }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    static func missingRequiredTools(
        for mediaKind: SupportedMediaKind,
        configuredPaths: [ExternalTool: String]
    ) -> [ExternalTool] {
        switch mediaKind {
        case .image:
            // ImageIO fallback exists; vips is optional but preferred.
            return []
        case .video:
            // AVFoundation works without ffmpeg.
            return []
        case .pdf:
            if resolve(tool: .ghostscript, configuredPath: configuredPaths[.ghostscript] ?? "") == nil {
                return [.ghostscript]
            }
            return []
        case .gif:
            if resolve(tool: .gifsicle, configuredPath: configuredPaths[.gifsicle] ?? "") == nil {
                return [.gifsicle]
            }
            return []
        case .unsupported:
            return []
        }
    }

    static func brewInstallArguments(for tools: [ExternalTool]) -> [String] {
        ["install"] + tools.map(\.brewPackage)
    }
}
