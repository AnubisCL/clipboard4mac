import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("shortcutKeyChars") private var shortcutKeyChars: String = "V"
    @AppStorage("shortcutModifiers") private var shortcutModifiers: Int = 7680 // Cmd+Option
    @State private var isRecordingShortcut = false

    @ObservedObject var store: HistoryStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Settings")
                .font(.headline)

            // Shortcut recorder
            VStack(alignment: .leading, spacing: 4) {
                Text("Shortcut")
                    .font(.subheadline)
                Button {
                    isRecordingShortcut = true
                } label: {
                    Text(isRecordingShortcut ? "Recording..." : formatCurrentShortcut())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }

            Divider()

            // Login at startup
            Toggle("Login at startup", isOn: $launchAtLogin)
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
            Button("Clear all history", role: .destructive) {
                Task { try? await store.clearAll() }
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private func formatCurrentShortcut() -> String {
        var parts: [String] = []
        let mod = NSEvent.ModifierFlags(rawValue: UInt(shortcutModifiers))
        if mod.contains(.command) { parts.append("⌘") }
        if mod.contains(.option) { parts.append("⌥") }
        if mod.contains(.shift) { parts.append("⇧") }
        if mod.contains(.control) { parts.append("⌃") }
        parts.append(shortcutKeyChars)
        return parts.joined()
    }
}
