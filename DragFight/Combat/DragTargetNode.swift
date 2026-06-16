import SpriteKit

final class DragTargetNode: SKNode {
    let targetType: DragTargetType
    private let hpBarBackground: SKShapeNode
    private let hpBarFill: SKShapeNode

    var maxHP: Int = 100
    private(set) var currentHP: Int = 100

    init(type: DragTargetType) {
        self.targetType = type
        hpBarBackground = SKShapeNode(rectOf: CGSize(width: 52, height: 5), cornerRadius: 2)
        hpBarFill = SKShapeNode(rectOf: CGSize(width: 52, height: 5), cornerRadius: 2)
        super.init()
        zPosition = 10
        setupNodes()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupNodes() {
        hpBarBackground.fillColor = NSColor(white: 0.1, alpha: 0.55)
        hpBarBackground.strokeColor = .clear
        addChild(hpBarBackground)

        hpBarFill.fillColor = NSColor(calibratedRed: 0.2, green: 0.85, blue: 0.35, alpha: 1)
        hpBarFill.strokeColor = .clear
        addChild(hpBarFill)

        updateHPBar(animated: false)
    }

    func updatePosition(_ point: CGPoint) {
        position = point
    }

    @discardableResult
    func applyDamage(_ amount: Int, hpEnabled: Bool) -> Int {
        guard hpEnabled else { return currentHP }
        currentHP = max(0, currentHP - amount)
        updateHPBar(animated: true)
        return currentHP
    }

    func resetHP() {
        currentHP = maxHP
        updateHPBar(animated: false)
    }

    func setHPVisible(_ visible: Bool) {
        hpBarBackground.isHidden = !visible
        hpBarFill.isHidden = !visible
    }

    func shake() {
        let shake = SKAction.sequence([
            SKAction.moveBy(x: -5, y: 0, duration: 0.025),
            SKAction.moveBy(x: 10, y: 2, duration: 0.05),
            SKAction.moveBy(x: -5, y: -2, duration: 0.025)
        ])
        run(shake)
    }

    private func updateHPBar(animated: Bool) {
        let ratio = CGFloat(currentHP) / CGFloat(maxHP)
        let width = max(2, 52 * ratio)
        let rect = CGRect(x: -width / 2, y: -2.5, width: width, height: 5)
        let path = CGPath(roundedRect: rect, cornerWidth: 2, cornerHeight: 2, transform: nil)
        if animated {
            hpBarFill.run(SKAction.customAction(withDuration: 0.08) { node, _ in
                (node as? SKShapeNode)?.path = path
            })
        } else {
            hpBarFill.path = path
        }
        if ratio < 0.3 {
            hpBarFill.fillColor = NSColor.systemRed
        } else if ratio < 0.6 {
            hpBarFill.fillColor = NSColor.systemYellow
        } else {
            hpBarFill.fillColor = NSColor(calibratedRed: 0.2, green: 0.85, blue: 0.35, alpha: 1)
        }
    }
}
