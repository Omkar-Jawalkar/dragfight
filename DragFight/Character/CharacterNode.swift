import SpriteKit

final class CharacterNode: SKSpriteNode {
    private(set) var state: CharacterState = .idle
    private var kind: CharacterKind = .knight
    private var animationFrames: [CharacterState: [SKTexture]] = [:]
    private let motionLines = SKNode()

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
        guard let frames = animationFrames[newState], !frames.isEmpty else { return }

        if frames.count == 1 {
            texture = frames[0]
            return
        }

        let animation = SKAction.animate(with: frames, timePerFrame: frameDuration(for: newState))
        if newState == .idle || newState == .run || newState == .ride || newState == .fight {
            run(SKAction.repeatForever(animation), withKey: "state")
        } else {
            run(animation, withKey: "state")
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
        animationFrames = [
            .idle: PixelArtGenerator.characterFrames(kind: kind, state: .idle, count: 2),
            .run: PixelArtGenerator.characterFrames(kind: kind, state: .run, count: 4),
            .ride: PixelArtGenerator.characterFrames(kind: kind, state: .ride, count: 2),
            .fight: PixelArtGenerator.characterFrames(kind: kind, state: .fight, count: 2),
            .jump: PixelArtGenerator.characterFrames(kind: kind, state: .jump, count: 2),
            .attack: PixelArtGenerator.characterFrames(kind: kind, state: .attack, count: 4),
            .celebrate: PixelArtGenerator.characterFrames(kind: kind, state: .celebrate, count: 3),
            .goodbye: PixelArtGenerator.characterFrames(kind: kind, state: .idle, count: 2)
        ]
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
