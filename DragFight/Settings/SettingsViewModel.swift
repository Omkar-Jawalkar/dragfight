import SwiftUI

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var settings: SettingsStore
    @Published var permissions: PermissionManager

    init(settings: SettingsStore = .shared, permissions: PermissionManager = .shared) {
        self.settings = settings
        self.permissions = permissions
    }

    func refreshPermissions() {
        permissions.refreshStatus()
    }
}
