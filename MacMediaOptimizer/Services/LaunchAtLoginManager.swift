import Foundation
import ServiceManagement

enum LaunchAtLoginError: LocalizedError {
    case registrationFailed(String)

    var errorDescription: String? {
        switch self {
        case let .registrationFailed(message):
            return message
        }
    }
}

enum LaunchAtLoginManager {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) throws {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            throw LaunchAtLoginError.registrationFailed(error.localizedDescription)
        }
    }

    static func syncWithStoredPreference() {
        let desired = AppSettings.launchAtLoginEnabled
        guard desired != isEnabled else { return }
        try? setEnabled(desired)
    }
}
