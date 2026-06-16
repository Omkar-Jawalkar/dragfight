import SpriteKit

final class CharacterNode: SKSpriteNode {
    private(set) var state: CharacterState = .idle
    private var kind: CharacterKind = .knight
    private var animations: [CharacterState: CharacterAnimation] = [:]
    private let motionLines = SKNode()

    /// On-screen height used when rendering sprite-sheet art (width follows the art's aspect).
    /// Tuned per kind so the visible character reads at a similar size despite different
    /// source frame paddings.
    private var spriteTargetHeight: CGFloat {
        switch kind {
        case .knight: return 132
        case .huntress: return 96
        case .koro: return 82
        }
    }
    private let proceduralSize = CGSize(width: 76, height: 76)

    init(kind: CharacterKind) {
        let texture = PixelArtGenerator.characterTexture(kind: kind, state: .idle, frame: 0)
        super.init(texture: texture, color: .clear, size: CGSize(width: 64, height: 64))
        self.kind = kind
        zPosition = 20
        motionLines.zPosition = -1
        motionLines.isHidden = true
        setupMotionLines()
        addChild(motionLines)
        buildAnimations()
        playState(.idle)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setKind(_ kind: CharacterKind) {
        guard self.kind != kind else { return }
        self.kind = kind
        buildAnimations()
        playState(state)
    }

    func playState(_ newState: CharacterState) {
        if newState != .attack,
           newState == state,
           (newState == .idle || newState == .run || newState == .ride || newState == .fight) {
            return
        }
        state = newState
        removeAction(forKey: "state")
        motionLines.isHidden = newState != .ride
        guard let animation = animations[newState], !animation.frames.isEmpty else { return }

        if animation.frames.count == 1 {
            texture = animation.frames[0]
            return
        }

        let action = SKAction.animate(
            with: animation.frames,
            timePerFrame: animation.timePerFrame,
            resize: false,
            restore: false
        )
        if newState == .idle || newState == .run || newState == .ride || newState == .fight {
            run(SKAction.repeatForever(action), withKey: "state")
        } else {
            run(action, withKey: "state")
        }
    }

    func playAttack() {
        removeAction(forKey: "state")
        state = .fight
        playState(.attack)
    }

    func setMotionLinesVisible(_ visible: Bool) {
        motionLines.isHidden = !visible || state != .ride
    }

    func faceToward(_ point: CGPoint) {
        xScale = abs(xScale) * (point.x >= position.x ? 1 : -1)
        motionLines.xScale = xScale >= 0 ? 1 : -1
    }

    private func setupMotionLines() {
        for index in 0..<3 {
            let line = SKShapeNode(rectOf: CGSize(width: 12 - CGFloat(index * 3), height: 2))
            line.fillColor = NSColor.white.withAlphaComponent(0.65 - CGFloat(index) * 0.15)
            line.strokeColor = .clear
            line.position = CGPoint(x: -18 - CGFloat(index * 7), y: CGFloat(index - 1) * 3)
            motionLines.addChild(line)
        }
    }

    private func buildAnimations() {
        let proceduralFrameCounts: [CharacterState: Int] = [
            .idle: 2, .run: 4, .ride: 2, .fight: 2,
            .jump: 2, .attack: 4, .celebrate: 3, .goodbye: 2
        ]

        var built: [CharacterState: CharacterAnimation] = [:]
        var usesSpriteSheet = false

        for state in CharacterState.allCases {
            if let sheet = CharacterSpriteLibrary.animation(kind: kind, state: state) {
                built[state] = sheet
                usesSpriteSheet = true
            } else {
                let proceduralState: CharacterState = state == .goodbye ? .idle : state
                let count = proceduralFrameCounts[state] ?? 2
                let frames = PixelArtGenerator.characterFrames(kind: kind, state: proceduralState, count: count)
                built[state] = CharacterAnimation(frames: frames, timePerFrame: frameDuration(for: state))
            }
        }

        animations = built
        applyBaseSize(usesSpriteSheet: usesSpriteSheet)
    }

    private func applyBaseSize(usesSpriteSheet: Bool) {
        guard usesSpriteSheet,
              let firstFrame = animations[.idle]?.frames.first ?? animations[.run]?.frames.first else {
            size = proceduralSize
            return
        }
        let frameSize = firstFrame.size()
        guard frameSize.height > 0 else {
            size = proceduralSize
            return
        }
        let scale = spriteTargetHeight / frameSize.height
        size = CGSize(width: frameSize.width * scale, height: frameSize.height * scale)
    }

    private func frameDuration(for state: CharacterState) -> TimeInterval {
        switch state {
        case .idle: return 0.22
        case .run: return 0.08
        case .ride: return 0.09
        case .fight: return 0.14
        case .jump: return 0.08
        case .attack: return 0.055
        case .celebrate: return 0.1
        case .goodbye: return 0.15
        }
    }
}
