import AppKit
import CoreGraphics

struct CursorSnapshot {
    let globalLocation: CGPoint
    let screen: NSScreen?
    let localLocation: CGPoint

    static func current() -> CursorSnapshot {
        let global = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(global, $0.frame, false) }
        let local: CGPoint
        if let screen {
            local = CGPoint(
                x: global.x - screen.frame.minX,
                y: global.y - screen.frame.minY
            )
        } else {
            local = global
        }
        return CursorSnapshot(globalLocation: global, screen: screen, localLocation: local)
    }
}

enum CursorTracker {
    static func globalLocation(from event: CGEvent) -> CGPoint {
        _ = event
        return NSEvent.mouseLocation
    }

    static func localLocation(on screen: NSScreen, global: CGPoint) -> CGPoint {
        CGPoint(x: global.x - screen.frame.minX, y: global.y - screen.frame.minY)
    }

    static func screen(containing global: CGPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(global, $0.frame, false) }
    }
}
