import Foundation
import SwiftUI
import ServiceManagement
import ApplicationServices

@MainActor
final class AppState: ObservableObject {
    static let shared = AppState()

    // Settings (persisted to UserDefaults)
    @Published var active: Bool { didSet { save("active", active); reevaluate() } }

    @Published var startEnabled: Bool { didSet { save("startEnabled", startEnabled); reevaluate() } }
    @Published var startHour: Int     { didSet { save("startHour", startHour); reevaluate() } }
    @Published var startMinute: Int   { didSet { save("startMinute", startMinute); reevaluate() } }

    @Published var endEnabled: Bool { didSet { save("endEnabled", endEnabled); reevaluate() } }
    @Published var endHour: Int     { didSet { save("endHour", endHour); reevaluate() } }
    @Published var endMinute: Int   { didSet { save("endMinute", endMinute); reevaluate() } }

    @Published var daysEnabled: Bool { didSet { save("daysEnabled", daysEnabled); reevaluate() } }
    /// Bit 0 = Sunday, bit 1 = Monday, ..., bit 6 = Saturday.
    @Published var daysMask: Int     { didSet { save("daysMask", daysMask); reevaluate() } }

    @Published var launchAtLogin: Bool { didSet { save("launchAtLogin", launchAtLogin); syncLoginItem() } }

    // Live state (not persisted)
    @Published var isJiggling: Bool = false
    @Published var statusText: String = "Off"
    @Published var accessibilityTrusted: Bool = false
    @Published var lastJiggleAt: Date? = nil

    private let defaults = UserDefaults.standard
    private var scheduler: Scheduler!

    private init() {
        let d = UserDefaults.standard
        active        = d.bool(forKey: "active")
        startEnabled  = d.bool(forKey: "startEnabled")
        startHour     = (d.object(forKey: "startHour")   as? Int) ?? 9
        startMinute   = (d.object(forKey: "startMinute") as? Int) ?? 0
        endEnabled    = d.bool(forKey: "endEnabled")
        endHour       = (d.object(forKey: "endHour")     as? Int) ?? 17
        endMinute     = (d.object(forKey: "endMinute")   as? Int) ?? 0
        daysEnabled   = d.bool(forKey: "daysEnabled")
        // Default: Mon-Fri (bits 1..5 = 0b0111110 = 62)
        daysMask      = (d.object(forKey: "daysMask") as? Int) ?? 0b0111110
        launchAtLogin = d.bool(forKey: "launchAtLogin")

        scheduler = Scheduler(state: self)
        scheduler.start()

        refreshAccessibility()

        // Re-check accessibility when app returns to foreground.
        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.refreshAccessibility() }
        }
    }

    private func save<T>(_ key: String, _ value: T) { defaults.set(value, forKey: key) }

    private func reevaluate() { scheduler?.evaluate() }

    func refreshAccessibility() {
        accessibilityTrusted = AXIsProcessTrusted()
    }

    /// Prompts the user (opens the Accessibility pane).
    func requestAccessibility() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    private func syncLoginItem() {
        let svc = SMAppService.mainApp
        do {
            switch svc.status {
            case .enabled:
                if !launchAtLogin { try svc.unregister() }
            case .notRegistered, .notFound:
                if launchAtLogin { try svc.register() }
            case .requiresApproval:
                // User must enable in System Settings; nothing we can do here.
                break
            @unknown default:
                if launchAtLogin { try svc.register() }
            }
        } catch {
            NSLog("mjig: SMAppService error: \(error)")
        }
    }
}
