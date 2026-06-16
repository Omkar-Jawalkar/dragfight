import AppKit
import CoreGraphics
import Foundation

enum DragPhase: Equatable {
    case idle
    case pendingDown
    case validating
    case dragging
    case rejected
}

struct DragEvent {
    enum Kind {
        case began(location: CGPoint)
        case moved(location: CGPoint)
        case ended(location: CGPoint)
    }

    let kind: Kind
}

final class DragStateMachine {
    var movementThreshold: CGFloat = 8
    private(set) var phase: DragPhase = .idle
    private var downLocation: CGPoint = .zero
    private var lastLocation: CGPoint = .zero
    private var pasteboardChangeCountAtDown: Int = 0
    private var validationAttempts: Int = 0
    private let maxValidationAttempts = 10

    func reset() {
        phase = .idle
        downLocation = .zero
        lastLocation = .zero
        pasteboardChangeCountAtDown = 0
        validationAttempts = 0
    }

    func handleMouseDown(at location: CGPoint) -> DragEvent? {
        phase = .pendingDown
        downLocation = location
        lastLocation = location
        pasteboardChangeCountAtDown = NSPasteboard(name: .drag).changeCount
        validationAttempts = 0
        return nil
    }

    func handleMouseMoved(at location: CGPoint) -> DragEvent? {
        lastLocation = location
        switch phase {
        case .idle, .rejected:
            return nil
        case .pendingDown:
            guard hasCrossedMovementThreshold(from: downLocation, to: location) else { return nil }
            return beginIfFileDrag(at: location)
        case .validating:
            validationAttempts += 1
            if let began = beginIfFileDrag(at: location) {
                return began
            }
            if validationAttempts >= maxValidationAttempts {
                phase = .rejected
            }
            return nil
        case .dragging:
            return DragEvent(kind: .moved(location: location))
        }
    }

    func handleMouseUp(at location: CGPoint) -> DragEvent? {
        defer { reset() }
        guard phase == .dragging else { return nil }
        return DragEvent(kind: .ended(location: location))
    }

    private func hasCrossedMovementThreshold(from start: CGPoint, to end: CGPoint) -> Bool {
        hypot(end.x - start.x, end.y - start.y) >= movementThreshold
    }

    private func beginIfFileDrag(at location: CGPoint) -> DragEvent? {
        guard DragContentInspector.isFileOrFolderDrag(sincePasteboardChangeCount: pasteboardChangeCountAtDown) else {
            if phase == .pendingDown {
                phase = .validating
                validationAttempts = 1
            }
            return nil
        }
        phase = .dragging
        return DragEvent(kind: .began(location: location))
    }
}
