import SpriteKit

struct SessionSettings {
    let characterKind: CharacterKind
    let attackInterval: TimeInterval
    let effectsEnabled: Bool
    let hpEnabled: Bool

    @MainActor
    static var current: SessionSettings {
        let store = SettingsStore.shared
        return SessionSettings(
            characterKind: store.characterKind,
            attackInterval: store.attackFrequency.interval,
            effectsEnabled: store.effectsEnabled,
            hpEnabled: store.hpMode == .enabled
        )
    }
}

final class GameScene: SKScene {
    private let worldNode = SKNode()
    private var character: CharacterNode?
    private var target: DragTargetNode?
    private var movement = CharacterMovement(position: .zero)
    private let combat = CombatSystem()
    private let effects = EffectsManager()

    private var cursorLocal: CGPoint = .zero
    private var previousCursorLocal: CGPoint = .zero
    private var secondsSinceCursorMove: TimeInterval = 0

    private var isSessionActive = false
    private var isEnding = false
    private var isRiding = false
    private var hpEnabled = true
    private var lastUpdateTime: TimeInterval = 0
    private var endCompletion: (() -> Void)?
    private var speedLineCooldown: TimeInterval = 0

    private let combatOffset = CGPoint(x: -26, y: -4)

    override init(size: CGSize) {
        super.init(size: size)
        anchorPoint = .zero
        addChild(worldNode)
    }

    required init?(coder aDecoder: NSCoder) {
        super.init(coder: aDecoder)
        anchorPoint = .zero
        addChild(worldNode)
    }

    func applySettings(
        characterKind: CharacterKind,
        attackInterval: TimeInterval,
        effectsEnabled: Bool,
        hpEnabled: Bool
    ) {
        combat.attackInterval = attackInterval
        combat.effectsEnabled = effectsEnabled
        combat.hpEnabled = hpEnabled
        self.hpEnabled = hpEnabled
        character?.setKind(characterKind)
        target?.setHPVisible(hpEnabled)
    }

    func beginSession(targetType: DragTargetType, cursorLocal: CGPoint, settings: SessionSettings) {
        cancelPendingEnd()
        worldNode.removeAllChildren()
        worldNode.alpha = 1
        position = .zero
        isSessionActive = true
        isEnding = false
        isRiding = false
        lastUpdateTime = 0
        speedLineCooldown = 0
        secondsSinceCursorMove = 0
        combat.reset()

        self.cursorLocal = cursorLocal
        previousCursorLocal = cursorLocal

        let spawnOffset = CGPoint(x: -65, y: -18)
        let characterStart = CGPoint(x: cursorLocal.x + spawnOffset.x, y: cursorLocal.y + spawnOffset.y)
        movement = CharacterMovement(position: characterStart)

        let characterNode = CharacterNode(kind: settings.characterKind)
        characterNode.position = characterStart
        characterNode.alpha = 0
        characterNode.run(SKAction.fadeIn(withDuration: 0.1))
        worldNode.addChild(characterNode)
        character = characterNode

        let targetNode = DragTargetNode(type: targetType)
        targetNode.position = offsetTarget(from: cursorLocal)
        targetNode.alpha = 0
        targetNode.run(SKAction.fadeIn(withDuration: 0.1))
        targetNode.setHPVisible(settings.hpEnabled)
        worldNode.addChild(targetNode)
        target = targetNode

        applySettings(
            characterKind: settings.characterKind,
            attackInterval: settings.attackInterval,
            effectsEnabled: settings.effectsEnabled,
            hpEnabled: settings.hpEnabled
        )
    }

    func updateCursor(local: CGPoint) {
        if hypot(local.x - cursorLocal.x, local.y - cursorLocal.y) > 0.5 {
            previousCursorLocal = cursorLocal
            secondsSinceCursorMove = 0
        }
        cursorLocal = local
        target?.updatePosition(offsetTarget(from: local))
    }

    func endSession(completion: @escaping () -> Void) {
        if isEnding {
            endCompletion = completion
            return
        }
        guard isSessionActive else {
            cleanupSession()
            completion()
            return
        }

        isEnding = true
        isSessionActive = false
        endCompletion = completion

        let victory = hpEnabled && (target?.currentHP ?? 1) <= 0
        let fadeDuration: TimeInterval = 0.2
        let holdDuration: TimeInterval = victory ? 0.75 : 0.3

        if victory {
            if let character, let target {
                character.position = combatPosition(relativeTo: target.position)
                character.playState(.celebrate)
                effects.playVictory(on: worldNode, at: target.position)
            }
        } else {
            character?.playState(.goodbye)
        }

        if !victory {
            worldNode.run(SKAction.fadeOut(withDuration: fadeDuration))
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + holdDuration + fadeDuration) { [weak self] in
            self?.finishEnding()
        }
    }

    func forceCleanup() {
        cancelPendingEnd()
        cleanupSession()
        endCompletion?()
        endCompletion = nil
    }

    override func update(_ currentTime: TimeInterval) {
        guard isSessionActive, !isEnding else { return }
        guard let character, let target else { return }

        let delta: TimeInterval
        if lastUpdateTime > 0 {
            delta = min(currentTime - lastUpdateTime, 1.0 / 30.0)
        } else {
            delta = 1.0 / 60.0
        }
        lastUpdateTime = currentTime
        secondsSinceCursorMove += delta

        let combatPos = combatPosition(relativeTo: target.position)
        let cursorMovingRecently = secondsSinceCursorMove < 0.15
        let cursorSpeed = cursorMovingRecently
            ? hypot(cursorLocal.x - previousCursorLocal.x, cursorLocal.y - previousCursorLocal.y) / CGFloat(max(delta, 0.001))
            : 0

        isRiding = cursorMovingRecently && cursorSpeed > 350

        if isRiding {
            let ridePosition = CGPoint(x: target.position.x - 22, y: target.position.y + 8)
            movement.position = ridePosition
            character.position = ridePosition
            character.faceToward(target.position)
            character.setMotionLinesVisible(true)
            if character.state != .attack && character.state != .ride {
                character.playState(.ride)
            }

            speedLineCooldown -= delta
            if speedLineCooldown <= 0, combat.effectsEnabled {
                effects.spawnSpeedLines(on: worldNode, at: target.position, facingRight: character.xScale >= 0)
                speedLineCooldown = 0.1
            }
        } else {
            character.setMotionLinesVisible(false)
            let distance = hypot(combatPos.x - character.position.x, combatPos.y - character.position.y)

            if distance > 6 {
                movement.update(target: combatPos, deltaTime: delta)
                character.position = movement.position
                character.faceToward(target.position)
                if movement.speed > 25, character.state != .attack, character.state != .run {
                    character.playState(.run)
                }
            } else {
                movement.position = combatPos
                character.position = combatPos
                character.faceToward(target.position)
                if character.state != .attack && character.state != .run && character.state != .ride {
                    character.playState(.fight)
                }
            }
        }

        combat.update(
            deltaTime: delta,
            character: character,
            target: target,
            scene: worldNode,
            effectsManager: effects
        )
    }

    private func combatPosition(relativeTo targetPosition: CGPoint) -> CGPoint {
        CGPoint(
            x: targetPosition.x + combatOffset.x,
            y: targetPosition.y + combatOffset.y
        )
    }

    private func offsetTarget(from cursor: CGPoint) -> CGPoint {
        CGPoint(x: cursor.x + 16, y: cursor.y + 16)
    }

    private func finishEnding() {
        let completion = endCompletion
        cleanupSession()
        completion?()
    }

    private func cleanupSession() {
        cancelPendingEnd()
        worldNode.removeAllActions()
        worldNode.removeAllChildren()
        worldNode.alpha = 1
        position = .zero
        character = nil
        target = nil
        isEnding = false
        isSessionActive = false
        isRiding = false
        lastUpdateTime = 0
        endCompletion = nil
    }

    private func cancelPendingEnd() {
        endCompletion = nil
    }
}
