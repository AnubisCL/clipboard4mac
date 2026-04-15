import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("shortcutKeycode") private var shortcutKeycode: Int = 9 // V
    @AppStorage("shortcutModifiers") private var shortcutModifiers: Int = 7680 // Cmd+Option
    @State private var isRecordingShortcut = false
    @State private var recordedShortcut: String = ""

    @ObservedObject var store: HistoryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("设置")
                .font(.headline)

            // Shortcut recorder
            VStack(alignment: .leading, spacing: 4) {
                Text("快捷键")
                    .font(.subheadline)

                ShortcutRecorderButton(
                    currentShortcut: formatCurrentShortcut(),
                    isRecording: $isRecordingShortcut,
                    onRecord: { keycode, modifiers in
                        shortcutKeycode = Int(keycode)
                        shortcutModifiers = Int(modifiers.rawValue)
                        // Update the global shortcut monitor
                        NotificationCenter.default.post(
                            name: .shortcutDidChange,
                            object: nil,
                            userInfo: ["keycode": Int(keycode), "modifiers": Int(modifiers.rawValue)]
                        )
                    }
                )
            }

            Divider()

            // Login at startup
            Toggle("开机自动启动", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { newValue in
                    do {
                        if newValue {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                    } catch {
                        launchAtLogin.toggle()
                    }
                }

            Divider()

            // Clear all history
            Button("清除所有历史记录", role: .destructive) {
                Task { try? await store.clearAll() }
            }
        }
        .padding(16)
        .frame(width: 300)
    }

    private func formatCurrentShortcut() -> String {
        var parts: [String] = []
        let mod = NSEvent.ModifierFlags(rawValue: UInt(shortcutModifiers))
        if mod.contains(.command) { parts.append("⌘") }
        if mod.contains(.option) { parts.append("⌥") }
        if mod.contains(.shift) { parts.append("⇧") }
        if mod.contains(.control) { parts.append("⌃") }
        parts.append(keycodeToString(UInt16(shortcutKeycode)))
        return parts.joined()
    }

    private func keycodeToString(_ keycode: UInt16) -> String {
        switch keycode {
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 10: return "B"
        case 11: return "Q"
        case 12: return "W"
        case 13: return "E"
        case 14: return "R"
        case 15: return "Y"
        case 16: return "T"
        case 26: return "0"
        case 28: return "2"
        case 29: return "1"
        case 30: return "9"
        case 31: return "O"
        case 32: return "U"
        case 33: return "8"
        case 34: return "I"
        case 35: return "P"
        case 36: return "↵"
        case 49: return "Space"
        case 51: return "⌫"
        default: return "Key\(keycode)"
        }
    }
}

// A button that starts recording keyboard shortcuts when clicked
struct ShortcutRecorderButton: NSViewRepresentable {
    let currentShortcut: String
    @Binding var isRecording: Bool
    let onRecord: (UInt16, NSEvent.ModifierFlags) -> Void

    func makeNSView(context: Context) -> RecorderButton {
        let button = RecorderButton()
        button.title = currentShortcut
        button.bezelStyle = .rounded
        button.isBordered = true
        button.target = context.coordinator
        button.action = #selector(Coordinator.startRecording)
        button.alignment = .center
        button.font = NSFont.systemFont(ofSize: 13)
        return button
    }

    func updateNSView(_ nsView: RecorderButton, context: Context) {
        context.coordinator.parent = self
        context.coordinator.button = nsView
        if !isRecording {
            nsView.title = currentShortcut
            nsView.keyEquivalent = ""
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    class Coordinator {
        var parent: ShortcutRecorderButton
        var button: RecorderButton?
        private var monitor: Any?

        init(parent: ShortcutRecorderButton) {
            self.parent = parent
        }

        @objc func startRecording() {
            parent.isRecording = true
            button?.title = "按下新的快捷键..."
            // Start listening for key events
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.handleKeyEvent(event)
                return nil // consume the event
            }
        }

        private func handleKeyEvent(_ event: NSEvent) {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let keycode = event.keyCode

            // Require at least one modifier
            guard !modifiers.isEmpty else {
                button?.title = "需要至少一个修饰键 (⌘⌥⇧⌃)"
                return
            }

            // Stop monitoring
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }

            parent.isRecording = false
            parent.onRecord(keycode, modifiers)

            // Format and display
            var parts: [String] = []
            if modifiers.contains(.command) { parts.append("⌘") }
            if modifiers.contains(.option) { parts.append("⌥") }
            if modifiers.contains(.shift) { parts.append("⇧") }
            if modifiers.contains(.control) { parts.append("⌃") }
            button?.title = parts.joined()
        }
    }
}

class RecorderButton: NSButton {
    override var canBecomeKeyView: Bool { true }
    override var acceptsFirstResponder: Bool { true }
}

extension Notification.Name {
    static let shortcutDidChange = Notification.Name("com.clipboard4mac.shortcutDidChange")
}
