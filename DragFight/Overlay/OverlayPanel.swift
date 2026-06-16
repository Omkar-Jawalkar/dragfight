import AppKit
import SpriteKit

final class OverlayPanel: NSPanel {
    let targetScreen: NSScreen
    let skView: SKView

    init(screen: NSScreen) {
        self.targetScreen = screen
        self.skView = SKView(frame: screen.frame)
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        configure()
    }

    private func configure() {
        level = .screenSaver
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isReleasedWhenClosed = false
        alphaValue = 0

        contentView?.wantsLayer = true
        contentView?.layer?.backgroundColor = NSColor.clear.cgColor
        contentView?.layer?.isOpaque = false

        skView.frame = contentView?.bounds ?? targetScreen.frame
        skView.autoresizingMask = [.width, .height]
        skView.allowsTransparency = true
        skView.preferredFramesPerSecond = 30
        skView.ignoresSiblingOrder = true
        skView.shouldCullNonVisibleNodes = true
        skView.isPaused = true
        skView.wantsLayer = true
        skView.layer?.backgroundColor = NSColor.clear.cgColor
        skView.layer?.isOpaque = false
        contentView?.addSubview(skView)
    }

    func showScene(_ scene: SKScene) {
        alphaValue = 0
        skView.isPaused = false
        skView.presentScene(scene)
        skView.layoutSubtreeIfNeeded()
        displayIfNeeded()

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.08
                self.animator().alphaValue = 1
            }
        }
    }

    func hideOverlay() {
        alphaValue = 0
        skView.isPaused = true
        skView.presentScene(nil)
        orderOut(nil)
    }
}
