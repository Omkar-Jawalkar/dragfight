import SpriteKit

/// A ready-to-play animation: the ordered frames plus how long each frame is shown.
struct CharacterAnimation {
    let frames: [SKTexture]
    let timePerFrame: TimeInterval
}

/// Loads animated character frames from sprite-sheet image assets, with automatic
/// fallback to the built-in procedural pixel art when no asset is present.
///
/// HOW TO ADD A HIGH-QUALITY CHARACTER (see README → "Custom Character Sprites"):
///   1. Download a CC0 pixel-art pack where each animation is one horizontal strip,
///      e.g. LuizMelo "Hero Knight" (https://luizmelo.itch.io/hero-knight).
///   2. In Xcode open `Assets.xcassets` and add an Image Set per animation, named
///      `<kind>_<state>` — e.g. `knight_idle`, `knight_run`, `huntress_run`, ...
///      (kinds: knight, huntress, koro — states: idle, run, ride, fight, jump,
///       attack, celebrate, goodbye).
///   3. Drag the matching strip PNG into each Image Set's 1x slot. In the Image Set's
///      attributes set "Scales" to "Single Scale" and "Resizing → Preserve Vector Data"
///      off so the pixels stay crisp.
///   4. Update the frame counts in `layout` below to match your pack and run.
///
/// You only need to add the animations you have — anything missing falls back to a
/// related state, and ultimately to the procedural art, so idle + run alone already
/// give a great result.
enum CharacterSpriteLibrary {

    /// Describes how one sprite-sheet image is sliced into frames.
    /// Strips are assumed to be a single horizontal row unless `columns`/`rows` are set.
    struct Strip {
        let frameCount: Int
        let fps: Double
        var columns: Int? = nil
        var rows: Int = 1
    }

    /// Frame layout per character + state. EDIT these counts/fps to match the
    /// sprite pack you drop in for each kind.
    private static func layout(for kind: CharacterKind) -> [CharacterState: Strip] {
        switch kind {
        case .knight:
            // "Free Knight" by Mattz Art (xzany) — 96x84 frames, horizontal strips.
            return [
                .idle:   Strip(frameCount: 7, fps: 8),
                .run:    Strip(frameCount: 8, fps: 12),
                .fight:  Strip(frameCount: 6, fps: 12),
                .attack: Strip(frameCount: 6, fps: 16),
                .jump:   Strip(frameCount: 5, fps: 12)
            ]
        case .huntress:
            // "Huntress" by LuizMelo (CC0) — 150x150 frames, tightly cropped to a shared box.
            // Ranged archer: the attack animation draws the bow, and the arrow does the damage.
            return [
                .idle:   Strip(frameCount: 8, fps: 8),
                .run:    Strip(frameCount: 8, fps: 12),
                .attack: Strip(frameCount: 5, fps: 16),
                .jump:   Strip(frameCount: 2, fps: 8)
            ]
        case .koro:
            // "Martial Hero" samurai (samuraiMack) by LuizMelo (CC0) — 200x200 frames,
            // tightly cropped to a shared 128x77 box. Melee swordsman (Zoro-inspired).
            return [
                .idle:   Strip(frameCount: 8, fps: 8),
                .run:    Strip(frameCount: 8, fps: 12),
                .attack: Strip(frameCount: 6, fps: 18),
                .jump:   Strip(frameCount: 2, fps: 8)
            ]
        }
    }

    /// If a state's sheet is missing, reuse a closely related state instead.
    private static let stateFallback: [CharacterState: CharacterState] = [
        .run: .idle,
        .ride: .run,
        .fight: .attack,
        .attack: .idle,
        .jump: .run,
        .celebrate: .idle,
        .goodbye: .idle
    ]

    private static var cache: [String: CharacterAnimation?] = [:]

    /// Decodes and caches every configured sprite animation so the first drag does not
    /// stall while images are loaded and sliced.
    static func preloadAll() {
        for kind in CharacterKind.allCases {
            for state in CharacterState.allCases {
                _ = animation(kind: kind, state: state)
            }
        }
    }

    /// Returns the sprite-sheet animation for a state, or `nil` if no asset is available
    /// (caller should then use procedural art).
    static func animation(kind: CharacterKind, state: CharacterState) -> CharacterAnimation? {
        let key = "\(kind.rawValue)-\(state.assetKey)"
        if let cached = cache[key] { return cached }
        let resolved = resolve(kind: kind, state: state, visited: [])
        cache[key] = resolved
        return resolved
    }

    private static func resolve(
        kind: CharacterKind,
        state: CharacterState,
        visited: Set<CharacterState>
    ) -> CharacterAnimation? {
        if let animation = loadStrip(kind: kind, state: state) {
            return animation
        }
        guard let fallback = stateFallback[state], !visited.contains(fallback) else { return nil }
        return resolve(kind: kind, state: fallback, visited: visited.union([state]))
    }

    private static func loadStrip(kind: CharacterKind, state: CharacterState) -> CharacterAnimation? {
        guard let strip = layout(for: kind)[state] else { return nil }
        guard let image = loadImage(named: "\(kind.rawValue)_\(state.assetKey)") else { return nil }

        let sheet = SKTexture(image: image)
        sheet.filteringMode = .nearest

        let columns = max(1, strip.columns ?? strip.frameCount)
        let rows = max(1, strip.rows)
        let frameWidth = 1.0 / CGFloat(columns)
        let frameHeight = 1.0 / CGFloat(rows)

        var frames: [SKTexture] = []
        frames.reserveCapacity(strip.frameCount)
        for index in 0..<strip.frameCount {
            let column = index % columns
            let row = index / columns
            guard row < rows else { break }
            let rect = CGRect(
                x: CGFloat(column) * frameWidth,
                y: 1.0 - CGFloat(row + 1) * frameHeight,
                width: frameWidth,
                height: frameHeight
            )
            let frame = SKTexture(rect: rect, in: sheet)
            frame.filteringMode = .nearest
            frames.append(frame)
        }

        guard !frames.isEmpty else { return nil }
        return CharacterAnimation(frames: frames, timePerFrame: 1.0 / max(strip.fps, 1))
    }

    private static func loadImage(named name: String) -> NSImage? {
        if let image = NSImage(named: name) {
            return image
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Sprites"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            return image
        }
        return nil
    }
}
