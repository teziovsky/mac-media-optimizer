import Foundation

enum SettingsPane: String, CaseIterable, Identifiable {
    case optimization
    case workflow
    case dependencies

    var id: String { rawValue }

    var title: String {
        switch self {
        case .optimization: return "Optimization"
        case .workflow: return "Workflow"
        case .dependencies: return "Dependencies"
        }
    }

    var icon: String {
        switch self {
        case .optimization: return "slider.horizontal.3"
        case .workflow: return "arrow.triangle.2.circlepath"
        case .dependencies: return "shippingbox"
        }
    }
}
