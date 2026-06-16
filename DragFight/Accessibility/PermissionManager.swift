import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

enum PermissionStatus: Equatable {
    case granted
    case notGranted
    case unknown
}

struct PermissionDiagnostics: Equatable {
    let bundleIdentifier: String
    let bundlePath: String
    let executablePath: String
    let axIsProcessTrusted: Bool
    let inputMonitoringPreflight: Bool
    let globalMonitorWorks: Bool
    let eventTapWorks: Bool

    var summary: String {
        if eventTapWorks || globalMonitorWorks {
            return "Drag detection should work."
        }
        if axIsProcessTrusted || inputMonitoringPreflight {
            return "System Settings shows access, but this running build may not match. Re-add this exact app path, then quit and relaunch."
        }
        return "No working permission detected for this running build."
    }
}

@MainActor
final class PermissionManager: ObservableObject {
    static let shared = PermissionManager()

    @Published private(set) var inputMonitoringStatus: PermissionStatus = .unknown
    @Published private(set) var accessibilityStatus: PermissionStatus = .unknown
    @Published private(set) var diagnostics = PermissionDiagnostics(
        bundleIdentifier: "",
        bundlePath: "",
        executablePath: "",
        axIsProcessTrusted: false,
        inputMonitoringPreflight: false,
        globalMonitorWorks: false,
        eventTapWorks: false
    )

    var appBundlePath: String {
        Bundle.main.bundleURL.path
    }

    private init() {
        refreshStatus()
    }

    func refreshStatus() {
        let axTrusted = AXIsProcessTrusted()
        let listenPreflight = CGPreflightListenEventAccess()
        let globalMonitorWorks = Self.canCreateGlobalMonitor()
        let eventTapWorks = Self.canCreateEventTap()

        inputMonitoringStatus = (listenPreflight || eventTapWorks) ? .granted : .notGranted
        accessibilityStatus = (axTrusted || globalMonitorWorks) ? .granted : .notGranted

        diagnostics = PermissionDiagnostics(
            bundleIdentifier: Bundle.main.bundleIdentifier ?? "unknown",
            bundlePath: Bundle.main.bundleURL.path,
            executablePath: Bundle.main.executableURL?.path ?? "unknown",
            axIsProcessTrusted: axTrusted,
            inputMonitoringPreflight: listenPreflight,
            globalMonitorWorks: globalMonitorWorks,
            eventTapWorks: eventTapWorks
        )

        objectWillChange.send()
    }

    var hasRequiredPermissions: Bool {
        diagnostics.eventTapWorks || diagnostics.globalMonitorWorks
    }

    var dragDetectionMethod: String {
        if diagnostics.eventTapWorks { return "Input Monitoring (event tap)" }
        if diagnostics.globalMonitorWorks { return "Accessibility (global monitor)" }
        return "None — permissions not active for this build"
    }

    /// Registers DragFight with macOS privacy (TCC) so it appears in System Settings lists.
    func registerWithPrivacyDatabase() {
        _ = CGRequestListenEventAccess()
        Self.probeEventTapRegistration()
        _ = requestAccessibility(prompt: false)
        refreshStatus()
    }

    @discardableResult
    func requestInputMonitoring() -> Bool {
        registerWithPrivacyDatabase()
        refreshStatus()
        return inputMonitoringStatus == .granted
    }

    @discardableResult
    func requestAccessibility(prompt: Bool = true) -> Bool {
        let options: CFDictionary = [
            kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt
        ] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refreshStatus()
        return accessibilityStatus == .granted
    }

    func openInputMonitoringSettings() {
        registerWithPrivacyDatabase()
        openSystemSettings(path: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    func openAccessibilitySettings() {
        _ = requestAccessibility(prompt: true)
        openSystemSettings(path: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func revealAppInFinder() {
        registerWithPrivacyDatabase()
        NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
    }

    func showManualSetupGuide() {
        registerWithPrivacyDatabase()

        let alert = NSAlert()
        alert.messageText = "Add DragFight to Input Monitoring"
        alert.informativeText = """
        1. Click "Reveal App in Finder"
        2. System Settings → Privacy & Security → Input Monitoring → "+"
        3. Select THIS DragFight.app from Finder
        4. Enable the checkbox
        5. Quit DragFight and run again from Xcode

        Running app:
        \(diagnostics.bundlePath)
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Reveal App in Finder")
        alert.addButton(withTitle: "Open Input Monitoring")
        alert.addButton(withTitle: "OK")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            revealAppInFinder()
            openInputMonitoringSettings()
        case .alertSecondButtonReturn:
            openInputMonitoringSettings()
        default:
            break
        }
    }

    func showAccessibilitySetupGuide() {
        registerWithPrivacyDatabase()

        let alert = NSAlert()
        alert.messageText = "Re-add Accessibility for THIS Build"
        alert.informativeText = """
        If you already enabled DragFight in Accessibility but Settings still says Not Granted, Xcode likely rebuilt the app with a new signature.

        Fix:
        1. System Settings → Privacy & Security → Accessibility
        2. Remove old DragFight entries if present
        3. Click "+" and select THIS app from Finder:
           \(diagnostics.bundlePath)
        4. Quit DragFight completely (menu → Quit)
        5. Run again from Xcode (⌘R)

        After relaunch, click "Refresh Permission Status" in Settings.
        """
        alert.alertStyle = .informational
        alert.addButton(withTitle: "Reveal App in Finder")
        alert.addButton(withTitle: "Open Accessibility")
        alert.addButton(withTitle: "OK")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            revealAppInFinder()
            openAccessibilitySettings()
        case .alertSecondButtonReturn:
            openAccessibilitySettings()
        default:
            break
        }
    }

    func quitAndPromptRelaunch() {
        let alert = NSAlert()
        alert.messageText = "Quit DragFight?"
        alert.informativeText = "After granting permissions in System Settings, you must quit and relaunch DragFight. Run it again from Xcode with ⌘R."
        alert.addButton(withTitle: "Quit Now")
        alert.addButton(withTitle: "Cancel")
        if alert.runModal() == .alertFirstButtonReturn {
            NSApplication.shared.terminate(nil)
        }
    }

    private func openSystemSettings(path: String) {
        guard let url = URL(string: path) else { return }
        NSWorkspace.shared.open(url)
    }

    private static func canCreateGlobalMonitor() -> Bool {
        guard let monitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown, handler: { _ in }) else {
            return false
        }
        NSEvent.removeMonitor(monitor)
        return true
    }

    private static func canCreateEventTap() -> Bool {
        guard CGPreflightListenEventAccess() else { return false }

        let mask = CGEventMask(1 << CGEventType.leftMouseDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: probeEventTapCallback,
            userInfo: nil
        ) else {
            return false
        }

        CGEvent.tapEnable(tap: tap, enable: false)
        return true
    }

    private static let probeEventTapCallback: CGEventTapCallBack = { _, _, event, _ in
        Unmanaged.passUnretained(event)
    }

    private static func probeEventTapRegistration() {
        _ = canCreateEventTap()
    }
}

private extension PermissionStatus {
    var isGranted: Bool {
        self == .granted
    }
}
