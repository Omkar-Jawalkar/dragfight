import AppKit
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var settings: SettingsStore
    @ObservedObject private var permissions = PermissionManager.shared
    @EnvironmentObject private var appModel: AppViewModel
    @State private var showAdvanced = false

    private var isReady: Bool { permissions.hasRequiredPermissions }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                permissionsCard
                characterCard
                combatCard
                effectsCard
            }
            .padding(20)
        }
        .frame(width: 480, height: 660)
        .background(Color(nsColor: .windowBackgroundColor))
        .onAppear { permissions.refreshStatus() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            permissions.refreshStatus()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(
                        colors: [Color.accentColor, Color.accentColor.opacity(0.65)],
                        startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: 46, height: 46)

            VStack(alignment: .leading, spacing: 2) {
                Text("DragFight")
                    .font(.title2.weight(.bold))
                Text(isReady ? "Ready — drag anything to play." : "Setup needed — grant Accessibility.")
                    .font(.callout)
                    .foregroundStyle(isReady ? Color.green : Color.orange)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 4) {
                Text("Enabled")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("", isOn: Binding(
                    get: { settings.isEnabled },
                    set: { appModel.setEnabled($0) }
                ))
                .toggleStyle(.switch)
                .labelsHidden()
            }
        }
    }

    // MARK: - Permissions

    private var permissionsCard: some View {
        card {
            sectionTitle("Permissions", systemImage: "lock.shield")

            statusBanner

            permissionRow(
                title: "Accessibility",
                subtitle: "Required for drag detection",
                systemImage: "figure.wave",
                status: permissions.accessibilityStatus,
                optional: false,
                action: { permissions.showAccessibilitySetupGuide() }
            )

            Divider().opacity(0.4)

            permissionRow(
                title: "Input Monitoring",
                subtitle: inputMonitoringIsOptional
                    ? "Optional — Accessibility already covers detection"
                    : "Alternative detection method",
                systemImage: "keyboard",
                status: inputMonitoringDisplayStatus,
                optional: inputMonitoringIsOptional,
                action: { permissions.showManualSetupGuide() }
            )

            if inputMonitoringIsOptional && permissions.inputMonitoringStatus != .granted {
                infoNote("Ticked the box but it still says not granted? macOS only applies Input Monitoring after a relaunch — but you don't need it: Accessibility is already running the show.")
            }

            DisclosureGroup(isExpanded: $showAdvanced) {
                VStack(alignment: .leading, spacing: 10) {
                    LabeledContent("Detection") {
                        Text(permissions.dragDetectionMethod)
                            .foregroundStyle(isReady ? .green : .orange)
                            .font(.callout)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Running build")
                            .font(.caption).foregroundStyle(.secondary)
                        Text(permissions.diagnostics.bundlePath)
                            .font(.caption.monospaced())
                            .textSelection(.enabled)
                            .foregroundStyle(.secondary)
                    }
                    Text(permissions.diagnostics.summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Button("Reveal in Finder") { permissions.revealAppInFinder() }
                        Button("Refresh") {
                            permissions.registerWithPrivacyDatabase()
                            permissions.refreshStatus()
                            appModel.applicationDidBecomeActive()
                        }
                        Button("Quit DragFight") { permissions.quitAndPromptRelaunch() }
                    }
                    .controlSize(.small)
                    .padding(.top, 2)
                }
                .padding(.top, 8)
            } label: {
                Text("Advanced / troubleshooting")
                    .font(.callout.weight(.medium))
            }
            .padding(.top, 2)
        }
    }

    private var statusBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: isReady ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 18))
                .foregroundStyle(isReady ? Color.green : Color.orange)
            Text(isReady
                 ? "Drag detection is active."
                 : "Grant Accessibility, then quit and relaunch from Xcode.")
                .font(.callout)
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 9)
                .fill((isReady ? Color.green : Color.orange).opacity(0.12))
        )
    }

    private var inputMonitoringIsOptional: Bool {
        permissions.accessibilityStatus == .granted && permissions.inputMonitoringStatus != .granted
    }

    private var inputMonitoringDisplayStatus: PermissionStatus {
        permissions.inputMonitoringStatus
    }

    @ViewBuilder
    private func permissionRow(
        title: String,
        subtitle: String,
        systemImage: String,
        status: PermissionStatus,
        optional: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 16))
                .frame(width: 24)
                .foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.body.weight(.medium))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }

            Spacer()

            statusBadge(status, optional: optional)

            if status != .granted {
                Button("Fix", action: action)
                    .controlSize(.small)
            }
        }
    }

    private func statusBadge(_ status: PermissionStatus, optional: Bool) -> some View {
        let (text, color): (String, Color)
        switch status {
        case .granted:
            (text, color) = ("Granted", .green)
        case .notGranted:
            (text, color) = optional ? ("Optional", .secondary) : ("Not Granted", .orange)
        case .unknown:
            (text, color) = ("Unknown", .secondary)
        }
        return Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(Capsule().fill(color.opacity(0.16)))
            .foregroundStyle(color)
    }

    private func infoNote(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .foregroundStyle(.secondary)
                .font(.caption)
            Text(text)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.04)))
    }

    // MARK: - Character

    private var characterCard: some View {
        card {
            sectionTitle("Character", systemImage: "person.fill")
            HStack(spacing: 10) {
                ForEach(CharacterKind.allCases) { kind in
                    characterTile(kind)
                }
            }
        }
    }

    private func characterTile(_ kind: CharacterKind) -> some View {
        let selected = settings.characterKind == kind
        return Button {
            settings.characterKind = kind
        } label: {
            VStack(spacing: 8) {
                Image(systemName: icon(for: kind))
                    .font(.system(size: 24))
                Text(kind.displayName)
                    .font(.callout.weight(.medium))
                Text(role(for: kind))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(selected ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1.6)
            )
            .foregroundStyle(selected ? Color.accentColor : Color.primary)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func icon(for kind: CharacterKind) -> String {
        switch kind {
        case .knight: return "shield.lefthalf.filled"
        case .huntress: return "figure.archery"
        case .koro: return "figure.fencing"
        }
    }

    private func role(for kind: CharacterKind) -> String {
        switch kind {
        case .knight: return "Melee"
        case .huntress: return "Ranged"
        case .koro: return "Combo"
        }
    }

    // MARK: - Combat

    private var combatCard: some View {
        card {
            sectionTitle("Combat", systemImage: "burst.fill")

            VStack(alignment: .leading, spacing: 6) {
                Text("Attack Frequency").font(.callout.weight(.medium))
                Picker("", selection: $settings.attackFrequency) {
                    ForEach(AttackFrequency.allCases) { frequency in
                        Text(frequency.displayName).tag(frequency)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            Divider().opacity(0.4)

            Toggle(isOn: Binding(
                get: { settings.hpMode == .enabled },
                set: { settings.hpMode = $0 ? .enabled : .disabled }
            )) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Health bars & victory").font(.body.weight(.medium))
                    Text("Show HP on the file and let the character win the fight.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    // MARK: - Effects

    private var effectsCard: some View {
        card {
            sectionTitle("Effects", systemImage: "sparkles")
            Toggle(isOn: $settings.effectsEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Visual Effects").font(.body.weight(.medium))
                    Text("Slashes, sparks, screen shake, and confetti.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    // MARK: - Building blocks

    private func sectionTitle(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.headline)
            .padding(.bottom, 2)
    }

    private func card<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color(nsColor: .controlBackgroundColor))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(Color.primary.opacity(0.07), lineWidth: 1)
        )
    }
}
