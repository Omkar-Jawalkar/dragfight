import Foundation

enum CharacterState: String, Equatable, CaseIterable {
    case idle
    case run
    case ride
    case fight
    case jump
    case attack
    case celebrate
    case goodbye

    /// Suffix used when looking up sprite-sheet image assets, e.g. "knight_idle".
    var assetKey: String { rawValue }
}
