import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @ObservedObject private var permissions = PermissionManager.shared
    @EnvironmentObject private var appModel: AppViewModel

    var body: some View {
        Form {
            Section("Permissions") {
                Text("Running build:")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text(permissions.diagnostics.bundlePath)
                    .font(.caption)
                    .textSelection(.enabled)

                permissionRow(
                    title: "Input Monitoring",
                    status: permissions.inputMonitoringStatus,
                    action: { permissions.showManualSetupGuide() }
                )
                permissionRow(
                    title: "Accessibility",
                    status: permissions.accessibilityStatus,
                    action: { permissions.showAccessibilitySetupGuide() }
                )

                LabeledContent("Detection method") {
                    Text(permissions.dragDetectionMethod)
                        .foregroundStyle(permissions.hasRequiredPermissions ? .green : .orange)
                }

                Text(permissions.diagnostics.summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                Button("Reveal DragFight.app in Finder") {
                    permissions.revealAppInFinder()
                }
                Button("Refresh Permission Status") {
                    permissions.registerWithPrivacyDatabase()
                    permissions.refreshStatus()
                    appModel.applicationDidBecomeActive()
                }
                Button("Quit DragFight (required after granting access)") {
                    permissions.quitAndPromptRelaunch()
                }
            }

            Section("Character") {
                Picker("Character", selection: $settings.characterKind) {
                    ForEach(CharacterKind.allCases) { kind in
                        Text(kind.displayName).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
            }

            Section("Combat") {
                Picker("Attack Frequency", selection: $settings.attackFrequency) {
                    ForEach(AttackFrequency.allCases) { frequency in
                        Text(frequency.displayName).tag(frequency)
                    }
                }
                Picker("HP Mode", selection: $settings.hpMode) {
                    ForEach(HPMode.allCases) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                }
            }

            Section("Effects") {
                Toggle("Visual Effects", isOn: $settings.effectsEnabled)
            }

            Section("Status") {
                Toggle("DragFight Enabled", isOn: Binding(
                    get: { settings.isEnabled },
                    set: { appModel.setEnabled($0) }
                ))
                Text(permissions.hasRequiredPermissions
                     ? "Ready — drag anything to play."
                     : "Not ready — grant permissions for the app path shown above, then quit and relaunch.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 460, height: 600)
        .onAppear {
            permissions.refreshStatus()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            permissions.refreshStatus()
        }
    }

    @ViewBuilder
    private func permissionRow(title: String, status: PermissionStatus, action: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
            Spacer()
            statusBadge(status)
            Button("Fix") { action() }
                .disabled(status == .granted)
        }
    }

    @ViewBuilder
    private func statusBadge(_ status: PermissionStatus) -> some View {
        switch status {
        case .granted:
            Text("Granted").foregroundStyle(.green)
        case .notGranted:
            Text("Not Granted").foregroundStyle(.orange)
        case .unknown:
            Text("Unknown").foregroundStyle(.secondary)
        }
    }
}
