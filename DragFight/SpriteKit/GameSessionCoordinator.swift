import AppKit
import SpriteKit

@MainActor
final class GameSessionCoordinator: ObservableObject {
    static let shared = GameSessionCoordinator()

    private(set) var activeScreen: NSScreen?
    private var scenes: [NSScreen: GameScene] = [:]
    private var settingsObserver: NSObjectProtocol?

    private init() {
        settingsObserver = NotificationCenter.default.addObserver(
            forName: .settingsDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.applySettings()
        }
    }

    func scene(for screen: NSScreen, size: CGSize) -> GameScene {
        if let existing = scenes[screen] {
            existing.size = size
            applySettings(to: existing)
            return existing
        }
        let scene = GameScene(size: size)
        scene.scaleMode = .resizeFill
        scene.backgroundColor = .clear
        applySettings(to: scene)
        scenes[screen] = scene
        return scene
    }

    func beginSession(on screen: NSScreen, targetType: DragTargetType, cursorLocal: CGPoint) {
        activeScreen = screen
        let scene = scene(for: screen, size: screen.frame.size)
        scene.beginSession(targetType: targetType, cursorLocal: cursorLocal, settings: SessionSettings.current)
    }

    func updateCursor(on screen: NSScreen, local: CGPoint) {
        activeScreen = screen
        scenes[screen]?.updateCursor(local: local)
    }

    func endSession(on screen: NSScreen, completion: @escaping () -> Void) {
        guard let scene = scenes[screen] else {
            completion()
            return
        }
        scene.endSession { [weak self] in
            self?.activeScreen = nil
            completion()
        }
    }

    func forceCleanupAll() {
        scenes.values.forEach { $0.forceCleanup() }
        activeScreen = nil
    }

    func pauseAll() {
        scenes.values.forEach { $0.isPaused = true }
    }

    func applySettings() {
        scenes.values.forEach { applySettings(to: $0) }
    }

    private func applySettings(to scene: GameScene) {
        let store = SettingsStore.shared
        scene.applySettings(
            characterKind: store.characterKind,
            attackInterval: store.attackFrequency.interval,
            effectsEnabled: store.effectsEnabled,
            hpEnabled: store.hpMode == .enabled
        )
    }
}
