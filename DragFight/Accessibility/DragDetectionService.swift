import AppKit
import CoreGraphics
import Foundation

protocol DragDetectionDelegate: AnyObject {
    func dragDetectionDidBegin(at location: CGPoint, targetType: DragTargetType)
    func dragDetectionDidMove(to location: CGPoint)
    func dragDetectionDidEnd(at location: CGPoint)
}

final class DragDetectionService {
    weak var delegate: DragDetectionDelegate?

    private let stateMachine = DragStateMachine()
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var tapThread: Thread?
    private var globalMonitor: Any?
    private var isRunning = false
    private var retainedSelf: Unmanaged<DragDetectionService>?

    func start() {
        guard !isRunning else { return }
        isRunning = true

        if startEventTap() {
            return
        }
        startGlobalMonitorFallback()
    }

    func stop() {
        isRunning = false
        stopEventTap()
        stopGlobalMonitor()
        stateMachine.reset()
    }

    // MARK: - CGEvent Tap

    private func startEventTap() -> Bool {
        let mask = (1 << CGEventType.leftMouseDown.rawValue)
            | (1 << CGEventType.leftMouseDragged.rawValue)
            | (1 << CGEventType.leftMouseUp.rawValue)

        let retained = Unmanaged.passRetained(self)
        retainedSelf = retained
        guard let tap = CGEvent.tapCreate(
            tap: .cghidEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: CGEventMask(mask),
            callback: DragDetectionService.eventTapCallback,
            userInfo: retained.toOpaque()
        ) else {
            retained.release()
            retainedSelf = nil
            return false
        }

        guard CGPreflightListenEventAccess() else {
            CGEvent.tapEnable(tap: tap, enable: false)
            retained.release()
            retainedSelf = nil
            return false
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        tapThread = Thread {
            guard let source = self.runLoopSource else { return }
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        tapThread?.name = "DragFight.EventTap"
        tapThread?.start()
        return true
    }

    private func stopEventTap() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopSourceInvalidate(source)
        }
        tapThread?.cancel()
        tapThread = nil
        eventTap = nil
        runLoopSource = nil
        retainedSelf?.release()
        retainedSelf = nil
    }

    private static let eventTapCallback: CGEventTapCallBack = { _, type, event, refcon in
        guard let refcon else { return Unmanaged.passUnretained(event) }
        let service = Unmanaged<DragDetectionService>.fromOpaque(refcon).takeUnretainedValue()
        service.process(event: event, type: type)
        return Unmanaged.passUnretained(event)
    }

    private func process(event: CGEvent, type: CGEventType) {
        let location = CursorTracker.globalLocation(from: event)
        switch type {
        case .leftMouseDown:
            if let dragEvent = stateMachine.handleMouseDown(at: location) {
                dispatch(dragEvent, location: location)
            }
        case .leftMouseDragged:
            if let dragEvent = stateMachine.handleMouseMoved(at: location) {
                dispatch(dragEvent, location: location)
            }
        case .leftMouseUp:
            if let dragEvent = stateMachine.handleMouseUp(at: location) {
                dispatch(dragEvent, location: location)
            }
        default:
            break
        }
    }

    // MARK: - NSEvent Fallback

    private func startGlobalMonitorFallback() {
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] event in
            guard let self else { return }
            let location = NSEvent.mouseLocation
            switch event.type {
            case .leftMouseDown:
                if let dragEvent = self.stateMachine.handleMouseDown(at: location) {
                    self.dispatch(dragEvent, location: location)
                }
            case .leftMouseDragged:
                if let dragEvent = self.stateMachine.handleMouseMoved(at: location) {
                    self.dispatch(dragEvent, location: location)
                }
            case .leftMouseUp:
                if let dragEvent = self.stateMachine.handleMouseUp(at: location) {
                    self.dispatch(dragEvent, location: location)
                }
            default:
                break
            }
        }
    }

    private func stopGlobalMonitor() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
    }

    // MARK: - Dispatch

    private func dispatch(_ event: DragEvent, location: CGPoint) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let delegate = self.delegate else { return }
            switch event.kind {
            case .began(let location):
                let targetType = DragContentInspector.guessTargetType(at: location)
                delegate.dragDetectionDidBegin(at: location, targetType: targetType)
            case .moved(let location):
                delegate.dragDetectionDidMove(to: location)
            case .ended(let location):
                delegate.dragDetectionDidEnd(at: location)
            }
        }
    }

    deinit {
        stop()
    }
}
