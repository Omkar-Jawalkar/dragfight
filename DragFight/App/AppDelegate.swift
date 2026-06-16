import AppKit
import SpriteKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var warmupView: SKView?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { _ in
            AppViewModel.shared.applicationDidBecomeActive()
        }

        DispatchQueue.global(qos: .utility).async {
            PixelArtGenerator.preloadAll()
        }

        DispatchQueue.main.async {
            CharacterSpriteLibrary.preloadAll()
            self.warmUpRenderer()
            AppViewModel.shared.applicationDidFinishLaunching()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    /// Forces SpriteKit/Metal to initialize and upload the character textures off-screen,
    /// so the first real drag renders instantly instead of flashing while it warms up.
    private func warmUpRenderer() {
        let view = SKView(frame: CGRect(x: 0, y: 0, width: 128, height: 128))
        view.allowsTransparency = true
        let scene = SKScene(size: CGSize(width: 128, height: 128))
        scene.backgroundColor = .clear
        scene.scaleMode = .resizeFill

        let character = CharacterNode(kind: .knight)
        character.position = CGPoint(x: 64, y: 64)
        scene.addChild(character)
        view.presentScene(scene)
        _ = view.texture(from: scene)

        warmupView = view
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.warmupView = nil
        }
    }
}
