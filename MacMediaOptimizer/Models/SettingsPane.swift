import Foundation

enum SettingsPane: String, CaseIterable, Identifiable {
    case general
    case optimization
    case shelf
    case pipelines
    case folders
    case dependencies

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "General"
        case .optimization: return "Optimization"
        case .shelf: return "Shelf"
        case .pipelines: return "Pipelines"
        case .folders: return "Folders"
        case .dependencies: return "Dependencies"
        }
    }

    var icon: String {
        switch self {
        case .general: return "gearshape"
        case .optimization: return "slider.horizontal.3"
        case .shelf: return "tray.and.arrow.down"
        case .pipelines: return "arrow.triangle.branch"
        case .folders: return "folder"
        case .dependencies: return "shippingbox"
        }
    }
}
