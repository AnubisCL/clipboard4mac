import AppKit
import Foundation
import CoreGraphics

@MainActor
final class GlobalShortcutMonitor {

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var fallbackGlobalMonitor: Any?
    private var fallbackLocalMonitor: Any?
    private var keycode: UInt16 = 9 // V key
    private var modifiers: NSEvent.ModifierFlags = [.command, .option]
    private let action: () -> Void

    var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    init(action: @escaping () -> Void) {
        self.action = action
        loadShortcut()

        // Listen for shortcut changes from SettingsView
        NotificationCenter.default.addObserver(
            forName: .shortcutDidChange, object: nil, queue: .main
        ) { [weak self] notification in
            guard let self,
                  let keycode = notification.userInfo?["keycode"] as? Int,
                  let modifiers = notification.userInfo?["modifiers"] as? Int else { return }
            self.updateShortcut(keycode: UInt16(keycode), modifiers: NSEvent.ModifierFlags(rawValue: UInt(modifiers)))
        }
    }

    func start() {
        if !isAccessibilityGranted {
            promptAccessibility()
            return
        }
        stop()

        // Use CGEvent tap with .defaultTap — this intercepts events at the
        // system level, allowing us to detect AND consume shortcuts so they
        // don't propagate to other apps (no conflicts).
        let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: eventMask,
            callback: { proxy, type, event, refcon -> Unmanaged<CGEvent>? in
                guard let refcon else { return Unmanaged.passUnretained(event) }

                let monitor = Unmanaged<GlobalShortcutMonitor>.fromOpaque(refcon).takeUnretainedValue()

                if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                    if let eventTap = monitor.eventTap {
                        CGEvent.tapEnable(tap: eventTap, enable: true)
                    }
                    return Unmanaged.passUnretained(event)
                }

                guard type == .keyDown else { return Unmanaged.passUnretained(event) }

                let nsEvent = NSEvent(cgEvent: event)!
                let eventKeycode = nsEvent.keyCode
                let eventModifiers = nsEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)

                if eventKeycode == monitor.keycode && eventModifiers == monitor.modifiers {
                    Task { @MainActor in
                        monitor.action()
                    }
                    // Return nil to consume the event — other apps won't see it
                    return nil
                }

                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            // Fallback to NSEvent monitors if CGEvent tap fails
            startFallback()
            return
        }

        self.eventTap = tap
        self.runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    private func startFallback() {
        // Remove old fallback monitors
        if let monitor = fallbackGlobalMonitor {
            NSEvent.removeMonitor(monitor)
            fallbackGlobalMonitor = nil
        }
        if let monitor = fallbackLocalMonitor {
            NSEvent.removeMonitor(monitor)
            fallbackLocalMonitor = nil
        }

        let keycode = self.keycode
        let modifiers = self.modifiers
        let action = self.action

        // Global: fires when OTHER apps are focused
        fallbackGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == modifiers {
                Task { @MainActor in action() }
            }
        }

        // Local: fires when OUR app is focused
        fallbackLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == modifiers {
                Task { @MainActor in action() }
                return nil // consume
            }
            return event
        }
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let source = runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
            }
            eventTap = nil
            runLoopSource = nil
        }
        if let monitor = fallbackGlobalMonitor {
            NSEvent.removeMonitor(monitor)
            fallbackGlobalMonitor = nil
        }
        if let monitor = fallbackLocalMonitor {
            NSEvent.removeMonitor(monitor)
            fallbackLocalMonitor = nil
        }
    }

    func promptAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    func updateShortcut(keycode: UInt16, modifiers: NSEvent.ModifierFlags) {
        self.keycode = keycode
        self.modifiers = modifiers
        saveShortcut()
        start()
    }

    private func loadShortcut() {
        let savedKeycode = UserDefaults.standard.integer(forKey: "shortcutKeycode")
        let savedModifiers = UserDefaults.standard.integer(forKey: "shortcutModifiers")
        if savedKeycode > 0 {
            keycode = UInt16(savedKeycode)
            modifiers = NSEvent.ModifierFlags(rawValue: UInt(savedModifiers))
        }
    }

    private func saveShortcut() {
        UserDefaults.standard.set(Int(keycode), forKey: "shortcutKeycode")
        UserDefaults.standard.set(Int(modifiers.rawValue), forKey: "shortcutModifiers")
    }
}
