import AppKit
import SwiftUI

struct MenuBarView: View {
    @EnvironmentObject private var settings: SettingsStore
    @EnvironmentObject private var appModel: AppViewModel

    var body: some View {
        Group {
            if settings.isEnabled {
                Button("Disable DragFight") {
                    appModel.setEnabled(false)
                }
            } else {
                Button("Enable DragFight") {
                    appModel.setEnabled(true)
                }
            }

            Button("Settings…") {
                SettingsWindowController.shared.show()
            }
            .keyboardShortcut(",", modifiers: [.command])

            Button("Fix Accessibility Access…") {
                PermissionManager.shared.showAccessibilitySetupGuide()
            }

            Button("Add to Input Monitoring…") {
                PermissionManager.shared.showManualSetupGuide()
            }

            Button("Request Permissions…") {
                appModel.requestPermissionsIfNeeded()
                appModel.presentPermissionPromptIfNeeded(force: true)
            }

            Divider()

            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .keyboardShortcut("q", modifiers: [.command])
        }
    }
}
