import AppKit
import Foundation

@MainActor
final class GlobalShortcutMonitor {

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var keycode: UInt16 = 9 // V key
    private var modifiers: NSEvent.ModifierFlags = [.command, .option]
    private let action: () -> Void

    var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    init(action: @escaping () -> Void) {
        self.action = action
        loadShortcut()
    }

    func start() {
        if !isAccessibilityGranted {
            // Prompt user to grant Accessibility permission
            promptAccessibility()
            return
        }
        stop()

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            if event.keyCode == self.keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == self.modifiers {
                Task { @MainActor in
                    self.action()
                }
            }
        }

        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == self.keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == self.modifiers {
                self.action()
                return nil
            }
            return event
        }
    }

    func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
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
