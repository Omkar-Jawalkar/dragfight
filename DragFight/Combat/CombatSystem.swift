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
        elapsedSinceAttack = 0

        let result = rollAttack()
        character.playAttack()
        character.faceToward(target.position)
        attackRecoveryRemaining = 0.12

        _ = target.applyDamage(result.damage, hpEnabled: hpEnabled)

        if effectsEnabled {
            effectsManager.playHit(
                on: scene,
                at: target.position,
                target: target,
                damage: result.damage,
                isCritical: result.isCritical
            )
        } else {
            let popup = DamagePopupNode(damage: result.damage, isCritical: result.isCritical)
            popup.position = CGPoint(x: target.position.x, y: target.position.y + 34)
            scene.addChild(popup)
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
