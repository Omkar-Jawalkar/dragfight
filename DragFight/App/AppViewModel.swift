import AppKit
import SwiftUI

@MainActor
final class AppViewModel: ObservableObject {
    static let shared = AppViewModel()

    @Published private(set) var isDragging = false

    private let settings = SettingsStore.shared
    private let permissions = PermissionManager.shared
    private let dragDetection = DragDetectionService()
    private let overlay = OverlayWindowController()
    private var hasPresentedPermissionPrompt = false

    private init() {
        dragDetection.delegate = self
        NotificationCenter.default.addObserver(
            forName: .settingsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleSettingsChange()
        }
    }

    func applicationDidFinishLaunching() {
        permissions.refreshStatus()
        requestPermissionsIfNeeded()
        presentPermissionPromptIfNeeded()

        if settings.isEnabled {
            startIfPermitted()
        }
    }

    func applicationDidBecomeActive() {
        permissions.refreshStatus()
        if settings.isEnabled {
            startIfPermitted()
        }
    }

    func setEnabled(_ enabled: Bool) {
        settings.isEnabled = enabled
        handleSettingsChange()
    }

    func requestPermissionsIfNeeded() {
        permissions.registerWithPrivacyDatabase()
    }

    func presentPermissionPromptIfNeeded(force: Bool = false) {
        guard !permissions.hasRequiredPermissions else { return }
        guard force || !hasPresentedPermissionPrompt else {
            if force {
                permissions.showManualSetupGuide()
            }
            return
        }
        hasPresentedPermissionPrompt = true
        permissions.showManualSetupGuide()
    }

    private func handleSettingsChange() {
        if settings.isEnabled {
            startIfPermitted()
        } else {
            dragDetection.stop()
            if isDragging {
                overlay.hideImmediately()
                isDragging = false
            }
        }
    }

    private func startIfPermitted() {
        permissions.refreshStatus()
        guard permissions.hasRequiredPermissions else { return }
        dragDetection.stop()
        dragDetection.start()
    }
}

extension AppViewModel: DragDetectionDelegate {
    func dragDetectionDidBegin(at location: CGPoint, targetType: DragTargetType) {
        guard settings.isEnabled else { return }
        guard let screen = CursorTracker.screen(containing: location) else { return }
        isDragging = true
        overlay.showOverlay(for: screen, targetType: targetType, cursorGlobal: location)
    }

    func dragDetectionDidMove(to location: CGPoint) {
        guard isDragging else { return }
        overlay.updateCursor(global: location)
    }

    func dragDetectionDidEnd(at location: CGPoint) {
        guard isDragging else { return }
        isDragging = false
        overlay.hideOverlay()
    }
}

private extension PermissionStatus {
    var isGranted: Bool {
        self == .granted
    }
}
