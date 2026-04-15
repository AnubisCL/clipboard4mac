import SwiftUI

@main
struct Clipboard4MacApp: App {
    @StateObject private var store = HistoryStore()
    @StateObject private var appState = AppState()

    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            Button("查看剪贴板记录") {
                openHistoryWindow()
            }
            .keyboardShortcut("v", modifiers: [.command, .option])

            Divider()

            Button("修改快捷键") {
                NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
            }

            Divider()

            Button("退出程序") {
                NSApp.terminate(nil)
            }
        }
        .menuBarExtraStyle(.menu)

        // History window — single source of truth
        Window("Clipboard4Mac - 剪贴板历史", id: "history") {
            HistoryWindowContent(store: store, appState: appState)
                .frame(width: 340, height: 450)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.topTrailing)

        Settings {
            SettingsView(store: store)
        }
    }

    private func openHistoryWindow() {
        // If window already exists and is visible, bring it to front
        if let existingWindow = NSApp.windows.first(where: { $0.title == "Clipboard4Mac - 剪贴板历史" && $0.isVisible }) {
            existingWindow.makeKeyAndOrderFront(nil)
            return
        }
        // Open new window via SwiftUI
        NSApp.activate(ignoringOtherApps: true)
        // Use environment openWindow — but we're in App struct, not a View
        // So we use NSApp to find and open it
        if let windowScene = NSApp.windows.first(where: { $0.title == "Clipboard4Mac - 剪贴板历史" }) {
            windowScene.makeKeyAndOrderFront(nil)
        }
    }
}

// History window content
struct HistoryWindowContent: View {
    @ObservedObject var store: HistoryStore
    @ObservedObject var appState: AppState

    @State private var searchText = ""
    @State private var items: [ClipboardItem] = []
    @State private var searchResults: [ClipboardItem]?
    @State private var loadCount = 50

    var displayedItems: [ClipboardItem] {
        if let searchResults { return searchResults }
        return items
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            TextField("搜索剪贴板历史", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .onChange(of: searchText) { newValue in
                    Task { await performSearch(query: newValue) }
                }

            Divider()

            // History list
            if displayedItems.isEmpty {
                Text("暂无记录")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(displayedItems.enumerated()), id: \.element.id) { index, item in
                            Button {
                                let pasteboard = NSPasteboard.general
                                pasteboard.clearContents()
                                pasteboard.setString(item.content, forType: .string)
                                // Close window after copy
                                NSApp.keyWindow?.close()
                            } label: {
                                ClipboardItemRow(item: item)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .onAppear {
                                if index == displayedItems.count - 1 && searchResults == nil {
                                    loadCount += 50
                                    Task {
                                        items = await store.loadRecent(count: loadCount)
                                    }
                                }
                            }
                            Divider()
                        }
                    }
                }
            }

            Divider()

            // Bottom bar
            HStack {
                Button("清除今天的历史") {
                    Task {
                        try? await store.clearToday()
                        items = await store.loadRecent(count: 50)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(.red)
                .font(.system(size: 12))
                .padding(.leading, 12)

                Spacer()
            }
            .padding(.vertical, 8)
        }
        .onAppear {
            appState.setupIfNeeded(store: store)
            Task {
                items = await store.loadRecent(count: 50)
            }
        }
    }

    private func performSearch(query: String) async {
        guard !query.isEmpty else {
            searchResults = nil
            return
        }
        searchResults = await store.search(query: query, days: 7)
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

        let historyWindowTitle = "Clipboard4Mac - 剪贴板历史"
        shortcutMonitor = GlobalShortcutMonitor {
            if let window = NSApp.windows.first(where: { $0.title == historyWindowTitle && $0.isVisible }) {
                window.close()
            } else {
                // Open the history window
                NSApp.activate(ignoringOtherApps: true)
                // Post notification to trigger window open
                NotificationCenter.default.post(name: .openHistoryWindow, object: nil)
            }
        }
        shortcutMonitor?.start()

        Task {
            try? await store.cleanupOldFiles(olderThanDays: 30)
        }
    }
}

extension Notification.Name {
    static let openHistoryWindow = Notification.Name("com.clipboard4mac.openHistoryWindow")
}
