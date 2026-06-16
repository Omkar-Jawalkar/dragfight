import AppKit
import SpriteKit

enum PixelArtGenerator {
    private static let nativeSize = 32
    private static let displayScale: CGFloat = 2.25
    private static var textureCache: [String: SKTexture] = [:]

    static func preloadAll() {
        for kind in CharacterKind.allCases {
            preloadCharacter(kind: kind)
            for type in DragTargetType.allCases {
                _ = targetTexture(for: type)
            }
        }
        _ = slashTexture(isCritical: false)
        _ = slashTexture(isCritical: true)
    }

    private static func preloadCharacter(kind: CharacterKind) {
        let frameCounts: [(CharacterState, Int)] = [
            (.idle, 2), (.run, 4), (.ride, 2), (.fight, 2), (.jump, 2),
            (.attack, 4), (.celebrate, 3), (.goodbye, 2)
        ]
        for (state, count) in frameCounts {
            for frame in 0..<count {
                _ = characterTexture(kind: kind, state: state, frame: frame)
            }
        }
    }

    static func characterTexture(kind: CharacterKind, state: CharacterState, frame: Int) -> SKTexture {
        let key = "char-\(kind.rawValue)-\(state)-\(frame)"
        return cachedTexture(key: key) {
            characterImage(kind: kind, state: state, frame: frame)
        }
    }

    static func characterFrames(kind: CharacterKind, state: CharacterState, count: Int) -> [SKTexture] {
        (0..<count).map { characterTexture(kind: kind, state: state, frame: $0) }
    }

    static func targetTexture(for type: DragTargetType) -> SKTexture {
        cachedTexture(key: "target-\(type.rawValue)") {
            targetImage(for: type)
        }
    }

    static func slashTexture(isCritical: Bool) -> SKTexture {
        cachedTexture(key: "slash-\(isCritical)") {
            slashImage(isCritical: isCritical)
        }
    }

    private static func cachedTexture(key: String, builder: () -> NSImage) -> SKTexture {
        if let cached = textureCache[key] {
            return cached
        }
        let texture = SKTexture(image: builder())
        texture.filteringMode = .nearest
        textureCache[key] = texture
        return texture
    }

    // MARK: - Character

    private static func characterImage(kind: CharacterKind, state: CharacterState, frame: Int) -> NSImage {
        var canvas = PixelCanvas(width: nativeSize, height: nativeSize)
        let palette = CharacterPalette(kind: kind)
        let bounce = bounceOffset(state: state, frame: frame)

        drawShadow(on: &canvas, state: state, frame: frame, bounce: bounce)
        drawCape(on: &canvas, palette: palette, state: state, frame: frame, bounce: bounce)
        drawLegs(on: &canvas, palette: palette, state: state, frame: frame, bounce: bounce)
        drawBody(on: &canvas, palette: palette, kind: kind, state: state, frame: frame, bounce: bounce)
        drawHead(on: &canvas, palette: palette, kind: kind, state: state, frame: frame, bounce: bounce)
        drawWeapon(on: &canvas, palette: palette, kind: kind, state: state, frame: frame, bounce: bounce)

        return canvas.toImage(displaySize: NSSize(
            width: CGFloat(nativeSize) * displayScale,
            height: CGFloat(nativeSize) * displayScale
        ))
    }

    private struct CharacterPalette {
        let outline: NSColor
        let hair: NSColor
        let skin: NSColor
        let skinShadow: NSColor
        let tunic: NSColor
        let tunicShadow: NSColor
        let trim: NSColor
        let cape: NSColor
        let pants: NSColor
        let boots: NSColor
        let weapon: NSColor
        let accent: NSColor

        init(kind: CharacterKind) {
            outline = NSColor(calibratedRed: 0.08, green: 0.08, blue: 0.12, alpha: 1)
            switch kind {
            case .knight:
                hair = NSColor(calibratedRed: 0.55, green: 0.38, blue: 0.22, alpha: 1)
                skin = NSColor(calibratedRed: 0.96, green: 0.78, blue: 0.62, alpha: 1)
                skinShadow = NSColor(calibratedRed: 0.78, green: 0.58, blue: 0.42, alpha: 1)
                tunic = NSColor(calibratedRed: 0.42, green: 0.48, blue: 0.62, alpha: 1)
                tunicShadow = NSColor(calibratedRed: 0.28, green: 0.32, blue: 0.45, alpha: 1)
                trim = NSColor(calibratedRed: 0.85, green: 0.72, blue: 0.28, alpha: 1)
                cape = NSColor(calibratedRed: 0.72, green: 0.14, blue: 0.18, alpha: 1)
                pants = NSColor(calibratedRed: 0.22, green: 0.24, blue: 0.34, alpha: 1)
                boots = NSColor(calibratedRed: 0.32, green: 0.22, blue: 0.14, alpha: 1)
                weapon = NSColor(white: 0.92, alpha: 1)
                accent = NSColor(calibratedRed: 0.55, green: 0.62, blue: 0.78, alpha: 1)
            case .huntress:
                hair = NSColor(calibratedRed: 0.1, green: 0.1, blue: 0.14, alpha: 1)
                skin = NSColor(calibratedRed: 0.82, green: 0.66, blue: 0.55, alpha: 1)
                skinShadow = NSColor(calibratedRed: 0.62, green: 0.48, blue: 0.4, alpha: 1)
                tunic = NSColor(calibratedRed: 0.14, green: 0.14, blue: 0.2, alpha: 1)
                tunicShadow = NSColor(calibratedRed: 0.08, green: 0.08, blue: 0.12, alpha: 1)
                trim = NSColor(calibratedRed: 0.65, green: 0.12, blue: 0.16, alpha: 1)
                cape = NSColor(calibratedRed: 0.12, green: 0.08, blue: 0.1, alpha: 1)
                pants = NSColor(calibratedRed: 0.1, green: 0.1, blue: 0.15, alpha: 1)
                boots = NSColor(calibratedRed: 0.12, green: 0.1, blue: 0.14, alpha: 1)
                weapon = NSColor(white: 0.82, alpha: 1)
                accent = NSColor(calibratedRed: 0.75, green: 0.12, blue: 0.15, alpha: 1)
            case .koro:
                hair = NSColor(calibratedRed: 0.28, green: 0.62, blue: 0.36, alpha: 1)
                skin = NSColor(calibratedRed: 0.92, green: 0.76, blue: 0.64, alpha: 1)
                skinShadow = NSColor(calibratedRed: 0.72, green: 0.56, blue: 0.46, alpha: 1)
                tunic = NSColor(calibratedRed: 0.14, green: 0.32, blue: 0.22, alpha: 1)
                tunicShadow = NSColor(calibratedRed: 0.08, green: 0.2, blue: 0.14, alpha: 1)
                trim = NSColor(calibratedRed: 0.85, green: 0.78, blue: 0.4, alpha: 1)
                cape = NSColor(calibratedRed: 0.1, green: 0.24, blue: 0.16, alpha: 1)
                pants = NSColor(calibratedRed: 0.12, green: 0.16, blue: 0.18, alpha: 1)
                boots = NSColor(calibratedRed: 0.16, green: 0.14, blue: 0.12, alpha: 1)
                weapon = NSColor(white: 0.85, alpha: 1)
                accent = NSColor(calibratedRed: 0.2, green: 0.5, blue: 0.3, alpha: 1)
            }
        }
    }

    private static func bounceOffset(state: CharacterState, frame: Int) -> Int {
        switch state {
        case .run: return frame % 2 == 0 ? 0 : 1
        case .ride: return -2
        case .fight: return frame % 2 == 0 ? 0 : 1
        case .jump: return frame == 0 ? 2 : 0
        case .celebrate: return frame == 1 ? 1 : 0
        default: return 0
        }
    }

    private static func drawShadow(on canvas: inout PixelCanvas, state: CharacterState, frame: Int, bounce: Int) {
        let width = state == .ride ? 14 : 10
        canvas.fillRect(x: 16 - width / 2, y: 3, width: width, height: 2, color: NSColor(white: 0, alpha: 0.25))
    }

    private static func drawCape(on canvas: inout PixelCanvas, palette: CharacterPalette, state: CharacterState, frame: Int, bounce: Int) {
        let y = 9 + bounce
        canvas.fillRect(x: 9, y: y, width: 14, height: 12, color: palette.cape)
        canvas.fillRect(x: 8, y: y + 1, width: 1, height: 10, color: palette.outline)
        canvas.fillRect(x: 23, y: y + 1, width: 1, height: 10, color: palette.outline)

        if state == .celebrate {
            canvas.fillRect(x: 7, y: y + 8, width: 4, height: 6, color: palette.cape)
            canvas.fillRect(x: 21, y: y + 8, width: 4, height: 6, color: palette.cape)
        } else if state == .ride {
            canvas.fillRect(x: 10, y: y + 6, width: 12, height: 6, color: palette.cape.withAlphaComponent(0.75))
        }
    }

    private static func drawBody(on canvas: inout PixelCanvas, palette: CharacterPalette, kind: CharacterKind, state: CharacterState, frame: Int, bounce: Int) {
        let y = 11 + bounce
        canvas.fillRect(x: 11, y: y, width: 10, height: 9, color: palette.tunic)
        canvas.fillRect(x: 11, y: y, width: 10, height: 1, color: palette.outline)
        canvas.fillRect(x: 11, y: y + 8, width: 10, height: 1, color: palette.tunicShadow)
        canvas.fillRect(x: 11, y: y + 6, width: 10, height: 2, color: palette.trim)
        canvas.fillRect(x: 13, y: y + 2, width: 6, height: 2, color: palette.accent)

        if kind == .knight {
            canvas.fillRect(x: 10, y: y + 1, width: 2, height: 3, color: palette.accent)
            canvas.fillRect(x: 20, y: y + 1, width: 2, height: 3, color: palette.accent)
        }

        if state == .celebrate {
            canvas.fillRect(x: 8, y: y + 3, width: 3, height: 6, color: palette.skin)
            canvas.fillRect(x: 21, y: y + 3, width: 3, height: 6, color: palette.skin)
            canvas.set(x: 8, y: y + 3, color: palette.outline)
            canvas.set(x: 23, y: y + 3, color: palette.outline)
        }
    }

    private static func drawHead(on canvas: inout PixelCanvas, palette: CharacterPalette, kind: CharacterKind, state: CharacterState, frame: Int, bounce: Int) {
        let y = 19 + bounce
        switch kind {
        case .knight:
            canvas.fillRect(x: 11, y: y, width: 10, height: 7, color: palette.accent)
            canvas.fillRect(x: 12, y: y + 1, width: 8, height: 5, color: palette.skin)
            canvas.fillRect(x: 13, y: y + 3, width: 6, height: 2, color: palette.outline)
            canvas.set(x: 14, y: y + 4, color: palette.skinShadow)
            canvas.set(x: 17, y: y + 4, color: palette.skinShadow)
            canvas.fillRect(x: 12, y: y + 6, width: 8, height: 2, color: palette.trim)
            canvas.fillRect(x: 11, y: y - 1, width: 10, height: 2, color: palette.accent)
            canvas.fillRect(x: 13, y: y - 2, width: 6, height: 1, color: palette.trim)
        case .huntress:
            canvas.fillRect(x: 11, y: y, width: 10, height: 8, color: palette.tunicShadow)
            canvas.fillRect(x: 12, y: y + 1, width: 8, height: 6, color: palette.hair)
            canvas.fillRect(x: 13, y: y + 3, width: 6, height: 2, color: palette.skin)
            canvas.set(x: 14, y: y + 3, color: palette.outline)
            canvas.set(x: 17, y: y + 3, color: palette.outline)
            canvas.fillRect(x: 10, y: y + 6, width: 3, height: 3, color: palette.hair)
            canvas.fillRect(x: 19, y: y + 6, width: 3, height: 3, color: palette.hair)
        case .koro:
            canvas.fillRect(x: 12, y: y + 1, width: 8, height: 6, color: palette.skin)
            canvas.set(x: 14, y: y + 3, color: palette.outline)
            canvas.set(x: 17, y: y + 3, color: palette.outline)
            canvas.fillRect(x: 11, y: y + 6, width: 10, height: 3, color: palette.hair)
            canvas.fillRect(x: 10, y: y + 4, width: 2, height: 4, color: palette.hair)
            canvas.fillRect(x: 20, y: y + 4, width: 2, height: 4, color: palette.hair)
            canvas.fillRect(x: 11, y: y + 5, width: 10, height: 1, color: palette.trim)
        }
    }

    private static func drawWeapon(on canvas: inout PixelCanvas, palette: CharacterPalette, kind: CharacterKind, state: CharacterState, frame: Int, bounce: Int) {
        let y = 12 + bounce
        drawSword(on: &canvas, palette: palette, state: state, frame: frame, y: y)
    }

    private static func drawSword(on canvas: inout PixelCanvas, palette: CharacterPalette, state: CharacterState, frame: Int, y: Int) {
        switch state {
        case .attack:
            switch frame % 4 {
            case 0:
                canvas.fillRect(x: 22, y: y + 1, width: 2, height: 9, color: palette.weapon)
                canvas.fillRect(x: 21, y: y, width: 4, height: 2, color: palette.trim)
                canvas.set(x: 22, y: y + 10, color: palette.outline)
            case 1:
                canvas.fillRect(x: 17, y: y + 6, width: 9, height: 2, color: palette.weapon)
                canvas.fillRect(x: 24, y: y + 4, width: 2, height: 6, color: palette.weapon)
                canvas.set(x: 25, y: y + 4, color: palette.outline)
            case 2:
                canvas.fillRect(x: 14, y: y + 8, width: 11, height: 2, color: palette.weapon)
                canvas.fillRect(x: 22, y: y + 6, width: 2, height: 2, color: palette.trim)
            default:
                canvas.fillRect(x: 20, y: y + 3, width: 2, height: 8, color: palette.weapon)
                canvas.fillRect(x: 19, y: y + 2, width: 4, height: 2, color: palette.trim)
            }
        case .fight:
            if frame % 2 == 0 {
                canvas.fillRect(x: 21, y: y, width: 2, height: 10, color: palette.weapon)
                canvas.fillRect(x: 20, y: y - 1, width: 4, height: 2, color: palette.trim)
            } else {
                canvas.fillRect(x: 18, y: y + 5, width: 8, height: 2, color: palette.weapon)
                canvas.fillRect(x: 24, y: y + 3, width: 2, height: 5, color: palette.weapon)
            }
        case .celebrate:
            canvas.fillRect(x: 7, y: y + 7, width: 2, height: 7, color: palette.weapon)
            canvas.fillRect(x: 23, y: y + 7, width: 2, height: 7, color: palette.weapon)
        default:
            canvas.fillRect(x: 21, y: y, width: 2, height: 10, color: palette.weapon)
            canvas.fillRect(x: 20, y: y - 1, width: 4, height: 2, color: palette.trim)
            canvas.set(x: 22, y: y + 10, color: palette.outline)
        }
    }

    private static func drawLegs(on canvas: inout PixelCanvas, palette: CharacterPalette, state: CharacterState, frame: Int, bounce: Int) {
        let baseY = 5 + bounce
        switch state {
        case .run:
            if frame % 2 == 0 {
                canvas.fillRect(x: 12, y: baseY, width: 3, height: 4, color: palette.pants)
                canvas.fillRect(x: 17, y: baseY + 1, width: 3, height: 3, color: palette.pants)
                canvas.fillRect(x: 11, y: baseY - 1, width: 4, height: 2, color: palette.boots)
                canvas.fillRect(x: 17, y: baseY, width: 4, height: 2, color: palette.boots)
            } else {
                canvas.fillRect(x: 12, y: baseY + 1, width: 3, height: 3, color: palette.pants)
                canvas.fillRect(x: 17, y: baseY, width: 3, height: 4, color: palette.pants)
                canvas.fillRect(x: 11, y: baseY, width: 4, height: 2, color: palette.boots)
                canvas.fillRect(x: 17, y: baseY - 1, width: 4, height: 2, color: palette.boots)
            }
        case .ride:
            canvas.fillRect(x: 11, y: baseY + 1, width: 4, height: 3, color: palette.pants)
            canvas.fillRect(x: 17, y: baseY + 1, width: 4, height: 3, color: palette.pants)
            canvas.fillRect(x: 10, y: baseY, width: 5, height: 2, color: palette.boots)
            canvas.fillRect(x: 17, y: baseY, width: 5, height: 2, color: palette.boots)
        case .jump:
            canvas.fillRect(x: 11, y: baseY + 2, width: 4, height: 3, color: palette.pants)
            canvas.fillRect(x: 17, y: baseY + 3, width: 4, height: 3, color: palette.pants)
            canvas.fillRect(x: 10, y: baseY + 1, width: 5, height: 2, color: palette.boots)
            canvas.fillRect(x: 17, y: baseY + 2, width: 5, height: 2, color: palette.boots)
        default:
            canvas.fillRect(x: 12, y: baseY, width: 3, height: 4, color: palette.pants)
            canvas.fillRect(x: 17, y: baseY, width: 3, height: 4, color: palette.pants)
            canvas.fillRect(x: 11, y: baseY - 1, width: 4, height: 2, color: palette.boots)
            canvas.fillRect(x: 17, y: baseY - 1, width: 4, height: 2, color: palette.boots)
        }
    }

    // MARK: - Targets

    private static func targetImage(for type: DragTargetType) -> NSImage {
        let size = NSSize(width: 32, height: 32)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.clear.setFill()
        NSRect(origin: .zero, size: size).fill()

        let paper = NSRect(x: 6, y: 8, width: 20, height: 18)
        NSColor(white: 0.96, alpha: 1).setFill()
        NSBezierPath(roundedRect: paper, xRadius: 2, yRadius: 2).fill()
        NSColor(white: 0.75, alpha: 1).setStroke()
        let border = NSBezierPath(roundedRect: paper, xRadius: 2, yRadius: 2)
        border.lineWidth = 1
        border.stroke()

        let fold = NSBezierPath()
        fold.move(to: NSPoint(x: 20, y: 26))
        fold.line(to: NSPoint(x: 26, y: 20))
        fold.line(to: NSPoint(x: 20, y: 20))
        fold.close()
        NSColor(white: 0.85, alpha: 1).setFill()
        fold.fill()

        let accent: NSColor
        switch type {
        case .file: accent = NSColor(calibratedRed: 0.35, green: 0.55, blue: 0.95, alpha: 1)
        case .image: accent = NSColor(calibratedRed: 0.9, green: 0.35, blue: 0.55, alpha: 1)
        case .text: accent = NSColor(calibratedRed: 0.25, green: 0.7, blue: 0.55, alpha: 1)
        case .generic: accent = NSColor(white: 0.5, alpha: 1)
        }
        accent.setFill()
        NSRect(x: 9, y: 18, width: 14, height: 3).fill()
        NSRect(x: 9, y: 13, width: 10, height: 2).fill()

        image.unlockFocus()
        image.size = NSSize(width: 52, height: 52)
        return image
    }

    private static func slashImage(isCritical: Bool) -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size)
        image.lockFocus()
        NSColor.clear.setFill()
        NSRect(origin: .zero, size: size).fill()

        let color = isCritical
            ? NSColor(calibratedRed: 1, green: 0.85, blue: 0.2, alpha: 1)
            : NSColor(calibratedRed: 1, green: 0.95, blue: 0.6, alpha: 1)
        color.setStroke()
        let path = NSBezierPath()
        path.lineWidth = isCritical ? 3 : 2
        path.move(to: NSPoint(x: 1, y: 12))
        path.curve(to: NSPoint(x: 14, y: 3), controlPoint1: NSPoint(x: 6, y: 14), controlPoint2: NSPoint(x: 12, y: 8))
        path.stroke()

        image.unlockFocus()
        image.size = NSSize(width: 56, height: 56)
        return image
    }
}

// MARK: - Pixel Canvas

private struct PixelCanvas {
    let width: Int
    let height: Int
    private var pixels: [NSColor]

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.pixels = Array(repeating: .clear, count: width * height)
    }

    mutating func set(x: Int, y: Int, color: NSColor) {
        guard x >= 0, x < width, y >= 0, y < height else { return }
        pixels[y * width + x] = color
    }

    mutating func fillRect(x: Int, y: Int, width w: Int, height h: Int, color: NSColor) {
        for dy in 0..<h {
            for dx in 0..<w {
                set(x: x + dx, y: y + dy, color: color)
            }
        }
    }

    func toImage(displaySize: NSSize) -> NSImage {
        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()
        for y in 0..<height {
            for x in 0..<width {
                let color = pixels[y * width + x]
                guard color.alphaComponent > 0 else { continue }
                color.setFill()
                NSRect(x: x, y: height - 1 - y, width: 1, height: 1).fill()
            }
        }
        image.unlockFocus()
        image.size = displaySize
        return image
    }
}
