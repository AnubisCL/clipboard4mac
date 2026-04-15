import SwiftUI

@main
struct Clipboard4MacApp: App {
    @StateObject private var store = HistoryStore()
    @StateObject private var appState = AppState()
    @State private var showHistoryWindow = false

    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            Button("查看剪贴板记录") {
                showHistoryWindow = true
            }
            .keyboardShortcut("v", modifiers: [.command, .option])

            Divider()

            Button("修改快捷键") {
                if #available(macOS 13.0, *) {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }
            }

            Divider()

            Button("退出程序") {
                NSApp.terminate(nil)
            }
        }
        .menuBarExtraStyle(.menu)

        // History popover window — opened via menu or global shortcut
        Window("Clipboard4Mac", id: "history") {
            HistoryWindowContent(
                store: store,
                appState: appState,
                onClose: {
                    // Close this window
                    if let window = NSApp.windows.first(where: { $0.title == "Clipboard4Mac" && $0.isVisible }) {
                        window.close()
                    }
                }
            )
            .frame(minWidth: 340, minHeight: 450)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.topTrailing)

        Settings {
            SettingsView(store: store)
        }
    }
}

// Content for the history window
struct HistoryWindowContent: View {
    @ObservedObject var store: HistoryStore
    @ObservedObject var appState: AppState
    let onClose: () -> Void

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
            HStack {
                TextField("搜索剪贴板历史", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: searchText) { newValue in
                        Task { await performSearch(query: newValue) }
                    }

                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 6)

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
                                onClose()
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
        .frame(width: 340, height: 450)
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

        shortcutMonitor = GlobalShortcutMonitor {
            // Open the history window via global shortcut
            Task { @MainActor in
                if let window = NSApp.windows.first(where: { $0.title == "Clipboard4Mac" && $0.isVisible }) {
                    window.close()
                } else {
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                    // Open the history window
                    if let url = URL(string: "clipboard4mac://history") {
                        NSApp.sendAction(Selector(("openURL:")), to: nil, from: url)
                    }
                }
            }
        }
        shortcutMonitor?.start()

        Task {
            try? await store.cleanupOldFiles(olderThanDays: 30)
        }
    }
}
