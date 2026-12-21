import Foundation
import ServiceManagement

enum LaunchAtLogin {
    private static let key = "launchAtLogin"

    static var isEnabled: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: key)
            apply()
        }
    }

    static func set(_ on: Bool) { isEnabled = on }

    /// Registers this bundle (wherever it is installed) when the user wants launch at login.
    static func apply() {
        let service = SMAppService.mainApp
        if isEnabled, service.status != .enabled { try? service.register() }
        if !isEnabled, service.status == .enabled { try? service.unregister() }
    }

    static func unregisterAndQuitIfRequested() {
        guard UserDefaults.standard.bool(forKey: "unregisterLoginItem") else { return }
        try? SMAppService.mainApp.unregister()
        exit(0)
    }
}
