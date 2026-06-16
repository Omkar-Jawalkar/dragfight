import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject {
    static let shared = SettingsWindowController()

    private var window: NSWindow?

    private override init() {
        super.init()
    }

    func show() {
        if window == nil {
            let content = SettingsView()
                .environmentObject(SettingsStore.shared)
                .environmentObject(PermissionManager.shared)
                .environmentObject(AppViewModel.shared)

            let hostingController = NSHostingController(rootView: content)
            let window = NSWindow(contentViewController: hostingController)
            window.title = "DragFight Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.setContentSize(NSSize(width: 480, height: 620))
            window.center()
            window.isReleasedWhenClosed = false
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(windowDidBecomeKey(_:)),
                name: NSWindow.didBecomeKeyNotification,
                object: window
            )
            self.window = window
        }

        PermissionManager.shared.refreshStatus()
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc private func windowDidBecomeKey(_ notification: Notification) {
        PermissionManager.shared.refreshStatus()
        AppViewModel.shared.applicationDidBecomeActive()
    }
}
