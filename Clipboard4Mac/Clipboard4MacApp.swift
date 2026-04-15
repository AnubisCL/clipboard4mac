import SwiftUI

@main
struct Clipboard4MacApp: App {
    @StateObject private var store = HistoryStore()
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            MenuBarView(
                store: store,
                appState: appState,
                onCopy: { item in
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(item.content, forType: .string)
                },
                onClose: {
                    NSApp.keyWindow?.close()
                }
            )
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store)
        }
    }
}

// Holds monitor and shortcut, connects to store on first appear
@MainActor
final class AppState: ObservableObject {
    let monitor = ClipboardMonitor()
    private var shortcutMonitor: GlobalShortcutMonitor?
    private var didSetup = false

    func setupIfNeeded(store: HistoryStore) {
        guard !didSetup else { return }
        didSetup = true

        // Wire monitor → store
        monitor.onNewContent = { [weak store] item in
            guard let store else { return }
            Task {
                let isDup = await store.handleDuplicateIfNeeded(item)
                if !isDup {
                    try? await store.append(item)
                }
            }
        }
        monitor.startMonitoring()

        // Sleep/wake
        let weakMonitor = self.monitor
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in weakMonitor.systemWillSleep() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in weakMonitor.systemDidWake() }
        }

        // Global shortcut
        shortcutMonitor = GlobalShortcutMonitor {
            if let window = NSApp.windows.first(where: { $0.isVisible && $0.level == .statusBar }) {
                window.close()
            }
        }
        shortcutMonitor?.start()

        // Cleanup old files
        Task {
            try? await store.cleanupOldFiles(olderThanDays: 30)
        }
    }
}
