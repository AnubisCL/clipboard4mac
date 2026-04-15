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

@MainActor
final class AppState: ObservableObject {
    let monitor = ClipboardMonitor()
    private var shortcutMonitor: GlobalShortcutMonitor?
    private var didSetup = false

    func setupIfNeeded(store: HistoryStore) {
        guard !didSetup else { return }
        didSetup = true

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

        shortcutMonitor = GlobalShortcutMonitor { [weak self] in
            self?.togglePopover()
        }
        shortcutMonitor?.start()

        Task {
            try? await store.cleanupOldFiles(olderThanDays: 30)
        }
    }

    private func togglePopover() {
        // MenuBarExtra(.window) creates an NSPanel at .statusBar level when open
        let popoverWindows = NSApp.windows.filter { $0.isVisible && $0.level == .statusBar }

        if let popover = popoverWindows.first {
            // Close the open popover
            popover.close()
        } else {
            // Open: find our status bar button by traversing the menu bar
            // and simulate a click to open the popover
            NSApp.activate(ignoringOtherApps: true)

            // Find the MenuBarExtra status item button.
            // SwiftUI registers it with the title we provided ("Clipboard4Mac").
            // We search the menu bar for it.
            if let button = findStatusBarButton() {
                button.performClick(nil)
            }
        }
    }

    private func findStatusBarButton() -> NSButton? {
        // The menu bar has a content view that contains all status items
        // We look for the button that has our accessibility label
        let menuBarContentView = NSStatusBar.system.statusItem(withLength: -1)

        // Better approach: use NSMenuBar's items — but MenuBarExtra isn't exposed
        // The actual reliable method: use CGEvent to simulate clicking
        // our icon in the menu bar

        // Find all windows and check for an NSStatusBarButton
        for window in NSApp.windows {
            if let button = searchForStatusBarButton(in: window.contentView) {
                return button
            }
        }

        // Last resort: enumerate status bar items via private API is not safe
        // Instead, use the notification approach
        return nil
    }

    private func searchForStatusBarButton(in view: NSView?) -> NSButton? {
        guard let view else { return nil }

        // Check if this is a status bar button with our label
        if let button = view as? NSButton {
            let label = button.accessibilityLabel()
            if label == "Clipboard4Mac" || button.accessibilityIdentifier() == "clipboard" {
                return button
            }
            // Check the image
            if let image = button.image, image.name() == "clipboard" {
                return button
            }
        }

        for subview in view.subviews {
            if let found = searchForStatusBarButton(in: subview) {
                return found
            }
        }
        return nil
    }
}
