import Foundation
import SpriteKit

struct AttackResult {
    let damage: Int
    let isCritical: Bool
}

final class CombatSystem {
    var attackInterval: TimeInterval = 0.5
    var hpEnabled: Bool = true
    var effectsEnabled: Bool = true
    var attackStyle: AttackStyle = .melee
    var projectileStyle: ProjectileStyle?
    /// Slash arcs drawn per melee hit (Koro lands a 3-hit katana combo).
    var meleeSlashes: Int = 1

    /// Melee attacks only land when the character is at least this close to the target.
    var meleeRange: CGFloat = 95
    /// Ranged attacks fire while within this distance (effectively always, on screen).
    var rangedRange: CGFloat = 2000

    private var elapsedSinceAttack: TimeInterval = 0
    private var attackRecoveryRemaining: TimeInterval = 0
    private let criticalDamage = 50
    private let criticalChance = 0.18

    func reset() {
        elapsedSinceAttack = 0
        attackRecoveryRemaining = 0
    }

    func update(
        deltaTime: TimeInterval,
        character: CharacterNode,
        target: DragTargetNode,
        scene: SKNode,
        effectsManager: EffectsManager
    ) {
        if attackRecoveryRemaining > 0 {
            attackRecoveryRemaining = max(0, attackRecoveryRemaining - deltaTime)
            if attackRecoveryRemaining == 0, character.state == .attack {
                character.playState(.fight)
            }
        }

        elapsedSinceAttack += deltaTime
        guard elapsedSinceAttack >= attackInterval else { return }

        let distance = hypot(
            character.position.x - target.position.x,
            character.position.y - target.position.y
        )

        // Gate by range. For melee this means the hit only lands once the character has
        // actually reached the target (no damage while running/catching up).
        let maxRange = attackStyle == .melee ? meleeRange : rangedRange
        guard distance <= maxRange else { return }

        elapsedSinceAttack = 0

        let result = rollAttack()
        character.playAttack()
        character.faceToward(target.position)
        attackRecoveryRemaining = 0.12

        switch attackStyle {
        case .melee:
            resolveHit(result, target: target, scene: scene, effects: effectsManager, at: target.position)
        case .ranged:
            let style = projectileStyle ?? .sphere
            let origin = CGPoint(x: character.position.x, y: character.position.y + 6)
            let impact = target.position
            effectsManager.spawnProjectile(style: style, from: origin, to: impact, on: scene) { [weak self, weak target] point in
                guard let self, let target else { return }
                self.resolveHit(result, target: target, scene: scene, effects: effectsManager, at: point)
            }
        }
    }

    private func resolveHit(
        _ result: AttackResult,
        target: DragTargetNode,
        scene: SKNode,
        effects: EffectsManager,
        at position: CGPoint
    ) {
        _ = target.applyDamage(result.damage, hpEnabled: hpEnabled)

        guard effectsEnabled else {
            let popup = DamagePopupNode(damage: result.damage, isCritical: result.isCritical)
            popup.position = CGPoint(x: position.x, y: position.y + 34)
            scene.addChild(popup)
            return
        }

        switch attackStyle {
        case .melee:
            effects.playHit(
                on: scene,
                at: position,
                target: target,
                damage: result.damage,
                isCritical: result.isCritical,
                slashes: meleeSlashes
            )
        case .ranged:
            effects.playImpact(
                on: scene,
                at: position,
                target: target,
                damage: result.damage,
                isCritical: result.isCritical,
                style: projectileStyle ?? .sphere
            )
        }
    }

    private func rollAttack() -> AttackResult {
        let isCritical = Double.random(in: 0...1) < criticalChance
        if isCritical {
            return AttackResult(damage: criticalDamage, isCritical: true)
        }
        let damage = Int.random(in: 6...15)
        return AttackResult(damage: damage, isCritical: false)
    }
}
