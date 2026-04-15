import AppKit
import Carbon.HIToolbox

@MainActor
final class GlobalShortcutMonitor {

    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private var keycode: UInt32 = 9 // V key
    private var carbonModifiers: UInt32 = 0x0100 | 0x0800 // cmdKey | optionKey
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
        loadShortcut()
        installEventHandler()

        NotificationCenter.default.addObserver(
            forName: .shortcutDidChange, object: nil, queue: .main
        ) { [weak self] notification in
            guard let self,
                  let keycode = notification.userInfo?["keycode"] as? Int,
                  let modifiers = notification.userInfo?["modifiers"] as? Int else { return }
            self.updateShortcut(
                keycode: UInt16(keycode),
                cocoaModifiers: NSEvent.ModifierFlags(rawValue: UInt(modifiers))
            )
        }
    }

    deinit {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
        }
        if let ref = eventHandlerRef {
            RemoveEventHandler(ref)
        }
    }

    func start() {
        stop()

        let hotKeyID = EventHotKeyID(
            signature: OSType(0x4342_4D41), // 'CBMA'
            id: 1
        )
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            keycode,
            carbonModifiers,
            hotKeyID,
            GetEventDispatcherTarget(),
            0,
            &ref
        )
        if status == noErr {
            hotKeyRef = ref
        }
    }

    func stop() {
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
    }

    func promptAccessibility() {
        // Carbon hotkeys don't require accessibility permission,
        // but keep this as a no-op for API compatibility.
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        InstallEventHandler(
            GetEventDispatcherTarget(),
            { _, event, userData -> OSStatus in
                guard let userData else { return OSStatus(eventNotHandledErr) }
                let monitor = Unmanaged<GlobalShortcutMonitor>.fromOpaque(userData).takeUnretainedValue()
                Task { @MainActor in
                    monitor.action()
                }
                return noErr
            },
            1,
            &eventType,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandlerRef
        )
    }

    private func updateShortcut(keycode: UInt16, cocoaModifiers: NSEvent.ModifierFlags) {
        self.keycode = UInt32(keycode)
        var mods: UInt32 = 0
        if cocoaModifiers.contains(.command) { mods |= UInt32(cmdKey) }
        if cocoaModifiers.contains(.option)  { mods |= UInt32(optionKey) }
        if cocoaModifiers.contains(.control) { mods |= UInt32(controlKey) }
        if cocoaModifiers.contains(.shift)   { mods |= UInt32(shiftKey) }
        self.carbonModifiers = mods
        saveShortcut()
        start()
    }

    private func loadShortcut() {
        let savedKeycode = UserDefaults.standard.integer(forKey: "shortcutKeycode")
        let savedModifiers = UserDefaults.standard.integer(forKey: "shortcutModifiers")
        if savedKeycode > 0 {
            keycode = UInt32(savedKeycode)
            let cocoaMods = NSEvent.ModifierFlags(rawValue: UInt(savedModifiers))
            var mods: UInt32 = 0
            if cocoaMods.contains(.command) { mods |= UInt32(cmdKey) }
            if cocoaMods.contains(.option)  { mods |= UInt32(optionKey) }
            if cocoaMods.contains(.control) { mods |= UInt32(controlKey) }
            if cocoaMods.contains(.shift)   { mods |= UInt32(shiftKey) }
            carbonModifiers = mods
        }
    }

    private func saveShortcut() {
        UserDefaults.standard.set(Int(keycode), forKey: "shortcutKeycode")
        // Convert Carbon modifiers back to Cocoa for storage
        var cocoaMods: UInt = 0
        if carbonModifiers & UInt32(cmdKey) != 0    { cocoaMods |= NSEvent.ModifierFlags.command.rawValue }
        if carbonModifiers & UInt32(optionKey) != 0 { cocoaMods |= NSEvent.ModifierFlags.option.rawValue }
        if carbonModifiers & UInt32(controlKey) != 0 { cocoaMods |= NSEvent.ModifierFlags.control.rawValue }
        if carbonModifiers & UInt32(shiftKey) != 0  { cocoaMods |= NSEvent.ModifierFlags.shift.rawValue }
        UserDefaults.standard.set(Int(cocoaMods), forKey: "shortcutModifiers")
    }
}
