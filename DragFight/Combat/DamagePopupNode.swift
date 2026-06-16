import SpriteKit

final class DamagePopupNode: SKNode {
    init(damage: Int, isCritical: Bool) {
        super.init()
        zPosition = 100

        if isCritical {
            let banner = SKLabelNode(fontNamed: "Menlo-Bold")
            banner.text = "CRITICAL!"
            banner.fontSize = 14
            banner.fontColor = NSColor(calibratedRed: 1, green: 0.55, blue: 0.1, alpha: 1)
            banner.position = CGPoint(x: 0, y: 18)
            addChild(banner)
        }

        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "-\(damage)"
        label.fontSize = isCritical ? 18 : 14
        label.fontColor = NSColor(calibratedRed: 0.95, green: 0.2, blue: 0.2, alpha: 1)
        label.position = CGPoint(x: 0, y: isCritical ? -2 : 0)
        addChild(label)

        runAnimation()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func runAnimation() {
        let move = SKAction.moveBy(x: CGFloat.random(in: -8...8), y: 32, duration: 0.5)
        move.timingMode = .easeOut
        let fade = SKAction.fadeOut(withDuration: 0.5)
        run(SKAction.group([move, fade])) { [weak self] in
            self?.removeFromParent()
        }
    }
}
