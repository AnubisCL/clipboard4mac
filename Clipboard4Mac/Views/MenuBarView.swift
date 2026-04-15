import SwiftUI

struct MenuBarView: View {
    @State private var searchText = ""
    @State private var items: [ClipboardItem] = []
    @State private var searchResults: [ClipboardItem]?
    @State private var loadCount = 50
    @FocusState private var isSearchFocused: Bool

    @ObservedObject var store: HistoryStore
    @ObservedObject var appState: AppState
    let onCopy: (ClipboardItem) -> Void
    let onClose: () -> Void

    var displayedItems: [ClipboardItem] {
        if let searchResults { return searchResults }
        return items
    }

    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            TextField("Search clipboard history", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 6)
                .focused($isSearchFocused)
                .onChange(of: searchText) { newValue in
                    Task { await performSearch(query: newValue) }
                }

            Divider()

            // History list
            if displayedItems.isEmpty {
                Text("No history")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(displayedItems.enumerated()), id: \.element.id) { index, item in
                            Button {
                                onCopy(item)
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
                Button("Clear today's history") {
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
        .frame(width: 320, height: 400)
        .onAppear {
            appState.setupIfNeeded(store: store)
            isSearchFocused = true
            Task {
                items = await store.loadRecent(count: 50)
            }
        }
        .background(
            EscapeKeyView(onEscape: onClose)
        )
    }

    private func performSearch(query: String) async {
        guard !query.isEmpty else {
            searchResults = nil
            return
        }
        searchResults = await store.search(query: query, days: 7)
    }
}

// NSViewRepresentable that listens for Escape key via NSEvent monitor
// (onKeyPress requires macOS 14+)
private struct EscapeKeyView: NSViewRepresentable {
    let onEscape: () -> Void

    func makeNSView(context: Context) -> NSView {
        let view = EscapeListeningView()
        view.onEscape = onEscape
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        (nsView as? EscapeListeningView)?.onEscape = onEscape
    }
}

private class EscapeListeningView: NSView {
    var onEscape: (() -> Void)?
    private var monitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                if event.keyCode == 53 { // Escape key
                    self?.onEscape?()
                    return nil
                }
                return event
            }
        } else {
            if let monitor {
                NSEvent.removeMonitor(monitor)
                self.monitor = nil
            }
        }
    }
}
