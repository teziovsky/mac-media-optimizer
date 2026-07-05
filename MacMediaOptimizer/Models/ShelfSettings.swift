import AppKit
import Foundation

enum ShelfAutoDismissDuration: Int, CaseIterable, Identifiable {
    case three = 3
    case five = 5
    case ten = 10
    case fifteen = 15
    case thirty = 30

    var id: Int { rawValue }

    var displayName: String { "\(rawValue)s" }

    static let `default`: ShelfAutoDismissDuration = .fifteen

    static func normalized(seconds: Int) -> ShelfAutoDismissDuration {
        ShelfAutoDismissDuration(rawValue: seconds) ?? .default
    }
}

enum ShelfScreenCorner: String, CaseIterable, Identifiable, Codable {
    case bottomRight
    case bottomLeft
    case topRight
    case topLeft

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .bottomRight: return "Bottom right"
        case .bottomLeft: return "Bottom left"
        case .topRight: return "Top right"
        case .topLeft: return "Top left"
        }
    }
}

enum ShelfModifierKey: String, CaseIterable, Identifiable, Codable {
    case none
    case shift
    case option
    case control
    case command

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .none: return "No modifier"
        case .shift: return "⇧ Shift"
        case .option: return "⌥ Option"
        case .control: return "⌃ Control"
        case .command: return "⌘ Command"
        }
    }

    func isPressed(in flags: NSEvent.ModifierFlags) -> Bool {
        switch self {
        case .none: return true
        case .shift: return flags.contains(.shift)
        case .option: return flags.contains(.option)
        case .control: return flags.contains(.control)
        case .command: return flags.contains(.command)
        }
    }
}
