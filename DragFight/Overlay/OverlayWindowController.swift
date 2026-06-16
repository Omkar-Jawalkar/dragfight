import AppKit

@MainActor
final class OverlayWindowController {
    private var panels: [NSScreen: OverlayPanel] = [:]
    private var activeScreen: NSScreen?
    private var currentTargetType: DragTargetType = .generic
    private var hideFallbackWorkItem: DispatchWorkItem?

    func showOverlay(for screen: NSScreen, targetType: DragTargetType, cursorGlobal: CGPoint) {
        hideFallbackWorkItem?.cancel()
        rebuildPanelsIfNeeded()
        activeScreen = screen
        currentTargetType = targetType

        let local = CursorTracker.localLocation(on: screen, global: cursorGlobal)
        GameSessionCoordinator.shared.beginSession(on: screen, targetType: targetType, cursorLocal: local)

        for (panelScreen, panel) in panels {
            if panelScreen == screen {
                let scene = GameSessionCoordinator.shared.scene(for: screen, size: panelScreen.frame.size)
                panel.showScene(scene)
            } else {
                panel.hideOverlay()
            }
        }
    }

    func updateCursor(global: CGPoint) {
        guard let screen = CursorTracker.screen(containing: global) else { return }
        let local = CursorTracker.localLocation(on: screen, global: global)

        if activeScreen != screen {
            activeScreen = screen
            rebuildPanelsIfNeeded()
            GameSessionCoordinator.shared.beginSession(on: screen, targetType: currentTargetType, cursorLocal: local)
        } else {
            GameSessionCoordinator.shared.updateCursor(on: screen, local: local)
        }

        for (panelScreen, panel) in panels {
            if panelScreen == screen {
                if panel.skView.scene == nil {
                    let scene = GameSessionCoordinator.shared.scene(for: screen, size: panelScreen.frame.size)
                    panel.showScene(scene)
                }
            } else {
                panel.hideOverlay()
            }
        }
    }

    func hideOverlay(completion: (() -> Void)? = nil) {
        hideFallbackWorkItem?.cancel()

        guard let screen = activeScreen ?? panels.keys.first else {
            panels.values.forEach { $0.hideOverlay() }
            activeScreen = nil
            completion?()
            return
        }

        GameSessionCoordinator.shared.endSession(on: screen) { [weak self] in
            self?.panels.values.forEach { $0.hideOverlay() }
            self?.activeScreen = nil
            self?.hideFallbackWorkItem?.cancel()
            completion?()
        }

        let fallback = DispatchWorkItem { [weak self] in
            guard let self else { return }
            GameSessionCoordinator.shared.forceCleanupAll()
            self.panels.values.forEach { $0.hideOverlay() }
            self.activeScreen = nil
            completion?()
        }
        hideFallbackWorkItem = fallback
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2, execute: fallback)
    }

    func hideImmediately() {
        hideFallbackWorkItem?.cancel()
        GameSessionCoordinator.shared.forceCleanupAll()
        panels.values.forEach { $0.hideOverlay() }
        activeScreen = nil
    }

    private func rebuildPanelsIfNeeded() {
        let screens = NSScreen.screens
        let existing = Set(panels.keys.map { ObjectIdentifier($0) })
        let current = Set(screens.map { ObjectIdentifier($0) })

        if existing != current {
            panels.values.forEach { $0.hideOverlay() }
            panels.removeAll()
            for screen in screens {
                panels[screen] = OverlayPanel(screen: screen)
            }
        }
    }
}
