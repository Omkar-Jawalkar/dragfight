import SpriteKit

final class EffectsManager {
    private var activeEffectCount = 0
    private let maxActiveEffects = 24

    func playHit(
        on scene: SKNode,
        at position: CGPoint,
        target: DragTargetNode,
        damage: Int,
        isCritical: Bool
    ) {
        guard activeEffectCount < maxActiveEffects else {
            spawnDamageOnly(on: scene, at: position, damage: damage, isCritical: isCritical)
            target.shake()
            return
        }

        spawnSlashArc(on: scene, at: position, isCritical: isCritical)
        if isCritical {
            spawnImpactBurst(on: scene, at: position, count: 6)
        }
        target.shake()
        spawnDamageOnly(on: scene, at: position, damage: damage, isCritical: isCritical)
    }

    func playVictory(on scene: SKNode, at position: CGPoint) {
        spawnConfetti(on: scene, origin: position)

        let label = SKLabelNode(fontNamed: "Menlo-Bold")
        label.text = "VICTORY!"
        label.fontSize = 26
        label.fontColor = NSColor(calibratedRed: 0.2, green: 0.85, blue: 0.35, alpha: 1)
        label.position = CGPoint(x: position.x, y: position.y + 72)
        label.zPosition = 200
        label.setScale(0.4)
        scene.addChild(label)
        label.run(SKAction.sequence([
            SKAction.scale(to: 1.15, duration: 0.15),
            SKAction.scale(to: 1.0, duration: 0.08),
            SKAction.wait(forDuration: 0.5)
        ]))
    }

    func spawnSpeedLines(on scene: SKNode, at position: CGPoint, facingRight: Bool) {
        guard activeEffectCount < maxActiveEffects else { return }
        let direction: CGFloat = facingRight ? -1 : 1
        for index in 0..<2 {
            let line = SKShapeNode(rectOf: CGSize(width: 14, height: 2))
            line.fillColor = NSColor.white.withAlphaComponent(0.5)
            line.strokeColor = .clear
            line.position = CGPoint(
                x: position.x + direction * (18 + CGFloat(index * 8)),
                y: position.y + CGFloat(index - 1) * 3
            )
            line.zPosition = 5
            scene.addChild(line)
            trackEffect()
            line.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: direction * 20, y: 0, duration: 0.1),
                    SKAction.fadeOut(withDuration: 0.1)
                ]),
                SKAction.run { [weak self] in self?.untrackEffect() },
                SKAction.removeFromParent()
            ]))
        }
    }

    private func spawnDamageOnly(on scene: SKNode, at position: CGPoint, damage: Int, isCritical: Bool) {
        let popup = DamagePopupNode(damage: damage, isCritical: isCritical)
        popup.position = CGPoint(x: position.x + CGFloat.random(in: -6...6), y: position.y + 36)
        scene.addChild(popup)
    }

    private func spawnSlashArc(on scene: SKNode, at position: CGPoint, isCritical: Bool) {
        trackEffect()
        let slash = SKShapeNode()
        let path = CGMutablePath()
        let radius: CGFloat = isCritical ? 26 : 18
        path.addArc(center: .zero, radius: radius, startAngle: .pi * 0.2, endAngle: .pi * 0.8, clockwise: false)
        slash.path = path
        slash.strokeColor = isCritical
            ? NSColor(calibratedRed: 1, green: 0.85, blue: 0.2, alpha: 1)
            : NSColor(calibratedRed: 1, green: 0.95, blue: 0.55, alpha: 1)
        slash.lineWidth = isCritical ? 3.5 : 2.5
        slash.glowWidth = isCritical ? 2 : 1
        slash.position = position
        slash.zPosition = 50
        slash.zRotation = CGFloat.random(in: -0.3 ... 0.3)
        scene.addChild(slash)
        slash.run(SKAction.sequence([
            SKAction.group([
                SKAction.fadeOut(withDuration: 0.12),
                SKAction.scale(to: 1.25, duration: 0.12)
            ]),
            SKAction.run { [weak self] in self?.untrackEffect() },
            SKAction.removeFromParent()
        ]))
    }

    private func spawnImpactBurst(on scene: SKNode, at position: CGPoint, count: Int) {
        for index in 0..<count {
            trackEffect()
            let spark = SKShapeNode(circleOfRadius: 2)
            spark.fillColor = index % 2 == 0 ? NSColor.systemYellow : NSColor.white
            spark.strokeColor = .clear
            spark.position = position
            spark.zPosition = 45
            scene.addChild(spark)
            let angle = (CGFloat(index) / CGFloat(count)) * .pi * 2
            let distance: CGFloat = 22
            spark.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(x: cos(angle) * distance, y: sin(angle) * distance, duration: 0.12),
                    SKAction.fadeOut(withDuration: 0.12)
                ]),
                SKAction.run { [weak self] in self?.untrackEffect() },
                SKAction.removeFromParent()
            ]))
        }
    }

    private func spawnConfetti(on scene: SKNode, origin: CGPoint) {
        let colors: [NSColor] = [.systemRed, .systemBlue, .systemGreen, .systemYellow, .systemPink]
        for index in 0..<16 {
            trackEffect()
            let piece = SKShapeNode(rectOf: CGSize(width: 5, height: 8), cornerRadius: 1)
            piece.fillColor = colors[index % colors.count]
            piece.strokeColor = .clear
            piece.position = origin
            piece.zPosition = 150
            scene.addChild(piece)
            piece.run(SKAction.sequence([
                SKAction.group([
                    SKAction.moveBy(
                        x: CGFloat.random(in: -80...80),
                        y: CGFloat.random(in: 35...90),
                        duration: 0.5
                    ),
                    SKAction.fadeOut(withDuration: 0.5)
                ]),
                SKAction.run { [weak self] in self?.untrackEffect() },
                SKAction.removeFromParent()
            ]))
        }
    }

    private func trackEffect() {
        activeEffectCount += 1
    }

    private func untrackEffect() {
        activeEffectCount = max(0, activeEffectCount - 1)
    }
}
