import Foundation
import AppKit

/// Polls the schedule every few seconds and turns the jiggler on/off
/// based on the user's settings. Also re-evaluates on sleep/wake so the
/// app picks up where it left off when the lid opens.
@MainActor
final class Scheduler {
    private weak var state: AppState?
    private let jiggler = Jiggler()
    private var timer: Timer?

    init(state: AppState) {
        self.state = state
        let nc = NSWorkspace.shared.notificationCenter
        nc.addObserver(self, selector: #selector(wakeEvent), name: NSWorkspace.didWakeNotification, object: nil)
        nc.addObserver(self, selector: #selector(wakeEvent), name: NSWorkspace.screensDidWakeNotification, object: nil)
        nc.addObserver(self, selector: #selector(wakeEvent), name: NSWorkspace.willSleepNotification, object: nil)
        jiggler.onJiggle = { [weak state] in
            state?.lastJiggleAt = Date()
        }
    }

    @objc private func wakeEvent() { evaluate() }

    func start() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.evaluate() }
        }
        evaluate()
    }

    func evaluate() {
        guard let s = state else { return }
        s.refreshAccessibility()
        let run = shouldRunNow(s)
        if run {
            jiggler.start()
            s.isJiggling = true
            s.statusText = "Jiggling"
        } else {
            jiggler.stop()
            s.isJiggling = false
            s.statusText = idleStatus(s)
        }
    }

    /// Explains *why* we're not jiggling right now.
    private func idleStatus(_ s: AppState) -> String {
        if !s.active { return "Off" }

        let now = Date()
        let cal = Calendar.current

        if s.daysEnabled {
            let weekday = cal.component(.weekday, from: now)
            if (s.daysMask & (1 << (weekday - 1))) == 0 {
                let names = cal.weekdaySymbols
                return "Off \(names[weekday - 1])"
            }
        }

        let comps = cal.dateComponents([.hour, .minute], from: now)
        let curMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        if s.startEnabled {
            let startMin = s.startHour * 60 + s.startMinute
            if curMin < startMin {
                return String(format: "Starts %02d:%02d", s.startHour, s.startMinute)
            }
        }
        if s.endEnabled {
            let endMin = s.endHour * 60 + s.endMinute
            if curMin >= endMin {
                return "Done for today"
            }
        }

        return "Waiting"
    }

    // MARK: - Decision

    private func shouldRunNow(_ s: AppState) -> Bool {
        guard s.active else { return false }

        let now = Date()
        let cal = Calendar.current

        if s.daysEnabled {
            let weekday = cal.component(.weekday, from: now) // 1=Sun ... 7=Sat
            if (s.daysMask & (1 << (weekday - 1))) == 0 { return false }
        }

        let comps = cal.dateComponents([.hour, .minute], from: now)
        let curMin = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)

        if s.startEnabled && s.endEnabled {
            let startMin = s.startHour * 60 + s.startMinute
            let endMin   = s.endHour   * 60 + s.endMinute
            if startMin <= endMin {
                if curMin < startMin || curMin >= endMin { return false }
            } else {
                // Overnight window, e.g. 22:00 -> 06:00
                if curMin >= endMin && curMin < startMin { return false }
            }
        } else {
            if s.startEnabled {
                let startMin = s.startHour * 60 + s.startMinute
                if curMin < startMin { return false }
            }
            if s.endEnabled {
                let endMin = s.endHour * 60 + s.endMinute
                if curMin >= endMin { return false }
            }
        }

        return true
    }
}
