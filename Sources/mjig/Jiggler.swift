import Foundation
import CoreGraphics
import IOKit
import IOKit.pwr_mgt

/// Posts tiny, alternating mouse-move events at the lowest level (HID tap)
/// so apps cannot tell them apart from physical input. Also holds a power
/// assertion so the system never goes to sleep while jiggling.
final class Jiggler {
    /// Jittered range between jiggles, in seconds. The actual gap is a
    /// fresh random pick each iteration, so the rhythm is never metronomic.
    private let interval: ClosedRange<TimeInterval> = 60...90

    /// Don't post movement unless the user has been idle this long
    /// (so we never fight a user who's actually using the machine).
    private let idleThreshold: TimeInterval = 30

    private let queue = DispatchQueue(label: "com.local.mjig.jiggler")
    private var timer: DispatchSourceTimer?
    private var assertionID: IOPMAssertionID = 0
    private var hasAssertion = false
    private var running = false

    /// Called on the main queue after each successful jiggle.
    var onJiggle: (() -> Void)?

    func start() {
        queue.sync {
            guard !running else { return }
            running = true
            createAssertion()
            scheduleNext(initial: true)
        }
    }

    func stop() {
        queue.sync {
            running = false
            timer?.cancel()
            timer = nil
            releaseAssertion()
        }
    }

    // MARK: - Internals

    /// One-shot timer that re-arms itself with a fresh random delay each time.
    private func scheduleNext(initial: Bool = false) {
        guard running else { return }
        let delay = initial ? 2 : TimeInterval.random(in: interval)
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + delay)
        t.setEventHandler { [weak self] in
            guard let self = self else { return }
            self.tick()
            self.scheduleNext()
        }
        t.resume()
        timer = t
    }

    private func tick() {
        guard running else { return }
        let anyInput = CGEventType(rawValue: ~UInt32(0)) ?? .mouseMoved
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        // Only jiggle when the user has actually been idle. This is the
        // "smart motion" default — we never fight live mouse input.
        guard idle >= idleThreshold else { return }
        jiggle()
    }

    /// Posts a small random move and immediately undoes it, so the cursor
    /// ends up exactly where the user left it.
    private func jiggle() {
        // hidSystemState makes our events indistinguishable from physical HID.
        guard let source = CGEventSource(stateID: .hidSystemState) else { return }
        let probe = CGEvent(source: source)
        guard let here = probe?.location else { return }

        let dx = CGFloat(Int.random(in: 1...3)) * (Bool.random() ? 1 : -1)
        let dy = CGFloat(Int.random(in: 1...2)) * (Bool.random() ? 1 : -1)
        let nudge = CGPoint(x: here.x + dx, y: here.y + dy)

        postMove(to: nudge, source: source)
        // Tiny pause so the two events register independently.
        usleep(15_000)
        postMove(to: here, source: source)

        if let cb = onJiggle {
            DispatchQueue.main.async(execute: cb)
        }
    }

    private func postMove(to point: CGPoint, source: CGEventSource) {
        guard let e = CGEvent(
            mouseEventSource: source,
            mouseType: .mouseMoved,
            mouseCursorPosition: point,
            mouseButton: .left
        ) else { return }
        // Posting at .cghidEventTap is the lowest tap; events appear to
        // originate at the HID layer rather than the session layer.
        e.post(tap: .cghidEventTap)
    }

    // MARK: - Power assertion

    private func createAssertion() {
        guard !hasAssertion else { return }
        let reason = "mjig keeping system awake" as CFString
        let result = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            reason,
            &assertionID
        )
        hasAssertion = (result == kIOReturnSuccess)
    }

    private func releaseAssertion() {
        if hasAssertion {
            IOPMAssertionRelease(assertionID)
            hasAssertion = false
        }
    }
}
