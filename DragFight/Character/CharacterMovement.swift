import CoreGraphics
import Foundation

struct CharacterMovement {
    var position: CGPoint
    var velocity: CGVector = .zero

    private let springK: CGFloat = 42
    private let damping: CGFloat = 14
    private let maxSpeed: CGFloat = 2200

    mutating func update(target: CGPoint, deltaTime: TimeInterval) {
        let dt = CGFloat(min(max(deltaTime, 1.0 / 120.0), 1.0 / 30.0))
        let desired = CGVector(dx: target.x - position.x, dy: target.y - position.y)
        let accel = CGVector(
            dx: desired.dx * springK - velocity.dx * damping,
            dy: desired.dy * springK - velocity.dy * damping
        )
        velocity.dx += accel.dx * dt
        velocity.dy += accel.dy * dt

        let speed = hypot(velocity.dx, velocity.dy)
        if speed > maxSpeed {
            let scale = maxSpeed / speed
            velocity.dx *= scale
            velocity.dy *= scale
        }

        position.x += velocity.dx * dt
        position.y += velocity.dy * dt
    }

    var speed: CGFloat {
        hypot(velocity.dx, velocity.dy)
    }
}
