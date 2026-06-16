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
    private var cursorVelocity: CGVector = .zero
    private var lastVelocitySample: CGPoint = .zero

    private var isSessionActive = false
    private var isEnding = false
    private var hpEnabled = true
    private var lastUpdateTime: TimeInterval = 0
    private var endCompletion: (() -> Void)?
    private var speedLineCooldown: TimeInterval = 0

    private var combatOffset = CGPoint(x: -74, y: -6)
    private let targetOffset = CGPoint(x: 4, y: 58)
    /// While the drag is moving, the character trails this far behind the file.
    private var trailDistance: CGFloat = 90
    /// The drag is considered "stopped" once the cursor has been still this long.
    private let settleDelay: TimeInterval = 0.16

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
        combat.attackStyle = characterKind.attackStyle
        combat.projectileStyle = characterKind.projectileStyle
        combat.meleeSlashes = characterKind.meleeSlashes
        self.hpEnabled = hpEnabled

        switch characterKind.attackStyle {
        case .melee:
            combatOffset = CGPoint(x: -48, y: -6)
            combat.meleeRange = 72
            trailDistance = 80
        case .ranged:
            combatOffset = CGPoint(x: -120, y: -8)
            trailDistance = 110
        }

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
        lastUpdateTime = 0
        speedLineCooldown = 0
        secondsSinceCursorMove = settleDelay
        cursorVelocity = .zero
        combat.reset()

        self.cursorLocal = cursorLocal
        previousCursorLocal = cursorLocal
        lastVelocitySample = cursorLocal

        let spawnOffset = CGPoint(x: -95, y: -12)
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

        // Smoothed cursor velocity, used for trailing-follow and settle detection.
        let dt = CGFloat(max(delta, 0.001))
        let instantaneous = CGVector(
            dx: (cursorLocal.x - lastVelocitySample.x) / dt,
            dy: (cursorLocal.y - lastVelocitySample.y) / dt
        )
        cursorVelocity.dx += (instantaneous.dx - cursorVelocity.dx) * 0.35
        cursorVelocity.dy += (instantaneous.dy - cursorVelocity.dy) * 0.35
        lastVelocitySample = cursorLocal

        let combatPos = combatPosition(relativeTo: target.position)
        let settled = secondsSinceCursorMove >= settleDelay

        // Pick where the character wants to be: trailing behind the drag while moving,
        // or its combat position once the drag has stopped.
        let followTarget: CGPoint
        if settled {
            followTarget = combatPos
        } else {
            let speed = hypot(cursorVelocity.dx, cursorVelocity.dy)
            if speed > 60 {
                let inverse = 1 / speed
                followTarget = CGPoint(
                    x: target.position.x - cursorVelocity.dx * inverse * trailDistance,
                    y: target.position.y - cursorVelocity.dy * inverse * trailDistance
                )
            } else {
                followTarget = combatPos
            }
        }

        // Always move smoothly toward the follow target so the character chases the drag
        // instead of teleporting/skipping to it.
        movement.update(target: followTarget, deltaTime: delta)
        character.position = movement.position
        character.faceToward(target.position)

        let distanceToCombat = hypot(
            combatPos.x - character.position.x,
            combatPos.y - character.position.y
        )
        let inPosition = settled && distanceToCombat <= 14

        if inPosition {
            character.setMotionLinesVisible(false)
            if character.state != .attack, character.state != .run, character.state != .fight {
                character.playState(.fight)
            }
            // Attacks only resolve when the drag has stopped and the character has
            // reached its attacking spot — so no phantom damage while dragging around.
            combat.update(
                deltaTime: delta,
                character: character,
                target: target,
                scene: worldNode,
                effectsManager: effects
            )
        } else {
            let fast = movement.speed > 360
            character.setMotionLinesVisible(fast)
            if character.state != .run {
                character.playState(.run)
            }
            if fast, combat.effectsEnabled {
                speedLineCooldown -= delta
                if speedLineCooldown <= 0 {
                    effects.spawnSpeedLines(on: worldNode, at: character.position, facingRight: character.xScale >= 0)
                    speedLineCooldown = 0.08
                }
            }
        }
    }

    private func combatPosition(relativeTo targetPosition: CGPoint) -> CGPoint {
        // Stand on whichever side the character is currently on so it doesn't cross over
        // or overlap the dragged file.
        let onLeft = (character?.position.x ?? targetPosition.x + combatOffset.x) <= targetPosition.x
        let dx = onLeft ? combatOffset.x : -combatOffset.x
        return CGPoint(
            x: targetPosition.x + dx,
            y: targetPosition.y + combatOffset.y
        )
    }

    private func offsetTarget(from cursor: CGPoint) -> CGPoint {
        CGPoint(x: cursor.x + targetOffset.x, y: cursor.y + targetOffset.y)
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
        lastUpdateTime = 0
        endCompletion = nil
    }

    private func cancelPendingEnd() {
        endCompletion = nil
    }
}
