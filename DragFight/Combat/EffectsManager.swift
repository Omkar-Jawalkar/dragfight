import SpriteKit

final class EffectsManager {
    private var activeEffectCount = 0
    private let maxActiveEffects = 24

    func playHit(
        on scene: SKNode,
        at position: CGPoint,
        target: DragTargetNode,
        damage: Int,
        isCritical: Bool,
        slashes: Int = 1
    ) {
        guard activeEffectCount < maxActiveEffects else {
            spawnDamageOnly(on: scene, at: position, damage: damage, isCritical: isCritical)
            target.shake()
            return
        }

        // A single swing for the knight, a rapid 3-hit fan for Koro's katana combo.
        let count = max(1, slashes)
        for index in 0..<count {
            let delay = TimeInterval(index) * 0.05
            let offset = count == 1 ? 0 : (CGFloat(index) - CGFloat(count - 1) / 2) * 10
            let tilt = count == 1 ? CGFloat(0) : (CGFloat(index) - CGFloat(count - 1) / 2) * 0.5
            scene.run(.sequence([
                .wait(forDuration: delay),
                .run { [weak self, weak scene] in
                    guard let self, let scene else { return }
                    self.spawnSlashArc(
                        on: scene,
                        at: CGPoint(x: position.x, y: position.y + offset),
                        isCritical: isCritical,
                        tilt: tilt
                    )
                }
            ]))
        }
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

    /// Flies a projectile from `from` to `to`, then calls `onHit` with the impact point.
    func spawnProjectile(
        style: ProjectileStyle,
        from: CGPoint,
        to: CGPoint,
        on scene: SKNode,
        onHit: @escaping (CGPoint) -> Void
    ) {
        let projectile: SKNode
        switch style {
        case .sphere: projectile = makeSphere()
        case .spell:  projectile = makeSpell()
        case .arrow:  projectile = makeArrow()
        }
        projectile.position = from
        projectile.zPosition = 60
        scene.addChild(projectile)

        let distance = hypot(to.x - from.x, to.y - from.y)
        let speed: CGFloat
        switch style {
        case .sphere: speed = 1100
        case .spell:  speed = 850
        case .arrow:  speed = 1500
        }
        let duration = TimeInterval(max(60, min(distance, 700)) / speed)

        let angle = atan2(to.y - from.y, to.x - from.x)
        let move = SKAction.move(to: to, duration: duration)
        move.timingMode = .easeIn

        if style == .spell || style == .arrow {
            projectile.zRotation = angle
        }

        projectile.run(.sequence([
            move,
            SKAction.run { onHit(to) },
            SKAction.removeFromParent()
        ]))
    }

    /// Impact feedback for ranged hits (used instead of the melee slash arc).
    func playImpact(
        on scene: SKNode,
        at position: CGPoint,
        target: DragTargetNode,
        damage: Int,
        isCritical: Bool,
        style: ProjectileStyle
    ) {
        target.shake()
        spawnDamageOnly(on: scene, at: position, damage: damage, isCritical: isCritical)

        guard activeEffectCount < maxActiveEffects else { return }
        let color: NSColor
        switch style {
        case .spell:  color = NSColor(calibratedRed: 0.65, green: 0.55, blue: 1, alpha: 1)
        case .sphere: color = NSColor(calibratedRed: 0.55, green: 0.82, blue: 1, alpha: 1)
        case .arrow:  color = NSColor(calibratedRed: 1, green: 0.92, blue: 0.55, alpha: 1)
        }
        let count = isCritical ? 8 : 5
        for index in 0..<count {
            trackEffect()
            let spark = SKShapeNode(circleOfRadius: style == .spell ? 3 : 2)
            spark.fillColor = index % 2 == 0 ? color : NSColor.white
            spark.strokeColor = .clear
            spark.glowWidth = style == .spell ? 2 : 0
            spark.position = position
            spark.zPosition = 55
            scene.addChild(spark)
            let angle = (CGFloat(index) / CGFloat(count)) * .pi * 2
            let dist: CGFloat = isCritical ? 26 : 18
            spark.run(.sequence([
                .group([
                    .moveBy(x: cos(angle) * dist, y: sin(angle) * dist, duration: 0.14),
                    .fadeOut(withDuration: 0.14)
                ]),
                .run { [weak self] in self?.untrackEffect() },
                .removeFromParent()
            ]))
        }
    }

    /// A swirling blue chakra energy orb (Rasengan-style).
    private func makeSphere() -> SKNode {
        let container = SKNode()

        let aura = SKShapeNode(circleOfRadius: 12)
        aura.fillColor = NSColor(calibratedRed: 0.30, green: 0.62, blue: 1, alpha: 0.28)
        aura.strokeColor = NSColor(calibratedRed: 0.55, green: 0.82, blue: 1, alpha: 0.85)
        aura.lineWidth = 1.5
        aura.glowWidth = 5
        container.addChild(aura)

        let core = SKShapeNode(circleOfRadius: 6)
        core.fillColor = NSColor(calibratedRed: 0.88, green: 0.96, blue: 1, alpha: 1)
        core.strokeColor = .clear
        core.glowWidth = 2
        container.addChild(core)

        let swirl = SKNode()
        for index in 0..<2 {
            let arc = SKShapeNode()
            let path = CGMutablePath()
            let start = CGFloat(index) * .pi
            path.addArc(center: .zero, radius: 9, startAngle: start, endAngle: start + .pi * 1.25, clockwise: false)
            arc.path = path
            arc.strokeColor = NSColor(calibratedRed: 0.6, green: 0.86, blue: 1, alpha: 0.9)
            arc.lineWidth = 2
            arc.glowWidth = 1
            swirl.addChild(arc)
        }
        container.addChild(swirl)
        swirl.run(.repeatForever(.rotate(byAngle: .pi * 2, duration: 0.1)))
        aura.run(.repeatForever(.sequence([
            .scale(to: 1.15, duration: 0.12),
            .scale(to: 0.92, duration: 0.12)
        ])))
        return container
    }

    /// A simple arrow pointing along +x (rotated to face the target by the caller).
    private func makeArrow() -> SKNode {
        let container = SKNode()

        let shaft = SKShapeNode(rectOf: CGSize(width: 18, height: 2))
        shaft.fillColor = NSColor(calibratedRed: 0.55, green: 0.38, blue: 0.2, alpha: 1)
        shaft.strokeColor = .clear
        container.addChild(shaft)

        let head = SKShapeNode()
        let tip = CGMutablePath()
        tip.move(to: CGPoint(x: 9, y: 4))
        tip.addLine(to: CGPoint(x: 16, y: 0))
        tip.addLine(to: CGPoint(x: 9, y: -4))
        tip.closeSubpath()
        head.path = tip
        head.fillColor = NSColor(white: 0.85, alpha: 1)
        head.strokeColor = .clear
        head.glowWidth = 1
        container.addChild(head)

        for sign in [CGFloat(1), CGFloat(-1)] {
            let fletch = SKShapeNode()
            let p = CGMutablePath()
            p.move(to: CGPoint(x: -9, y: 0))
            p.addLine(to: CGPoint(x: -12, y: 4 * sign))
            p.addLine(to: CGPoint(x: -6, y: 0))
            p.closeSubpath()
            fletch.path = p
            fletch.fillColor = NSColor(calibratedRed: 0.85, green: 0.2, blue: 0.22, alpha: 1)
            fletch.strokeColor = .clear
            container.addChild(fletch)
        }
        return container
    }

    private func makeSpell() -> SKNode {
        let container = SKNode()
        let aura = SKShapeNode(circleOfRadius: 10)
        aura.fillColor = NSColor(calibratedRed: 0.5, green: 0.35, blue: 0.95, alpha: 0.35)
        aura.strokeColor = NSColor(calibratedRed: 0.6, green: 0.85, blue: 1, alpha: 0.85)
        aura.lineWidth = 2
        aura.glowWidth = 4
        container.addChild(aura)
        let core = SKShapeNode(circleOfRadius: 5)
        core.fillColor = NSColor(calibratedRed: 0.9, green: 0.92, blue: 1, alpha: 1)
        core.strokeColor = .clear
        container.addChild(core)
        aura.run(.repeatForever(.sequence([
            .scale(to: 1.25, duration: 0.16),
            .scale(to: 0.9, duration: 0.16)
        ])))
        return container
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

    private func spawnSlashArc(on scene: SKNode, at position: CGPoint, isCritical: Bool, tilt: CGFloat = 0) {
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
        slash.zRotation = tilt + CGFloat.random(in: -0.15 ... 0.15)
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
