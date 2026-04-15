import Foundation
import AppKit
import Combine

@MainActor final class ClipboardMonitor: ObservableObject {

    @Published var currentChangeCount: Int
    @Published private(set) var isMonitoring = false

    var onNewContent: ((ClipboardItem) -> Void)?

    private var timer: Timer?

    init() {
        self.currentChangeCount = NSPasteboard.general.changeCount
    }

    // MARK: - Monitoring lifecycle

    func startMonitoring() {
        guard !isMonitoring else { return }
        isMonitoring = true
        timer = Timer.scheduledTimer(
            withTimeInterval: 0.5,
            repeats: true
        ) { [weak self] _ in
            self?.tick()
        }
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        isMonitoring = false
    }

    private func tick() {
        guard checkForChanges() else { return }
        guard let content = readClipboardContent() else { return }
        let item = ClipboardItem(content: content)
        onNewContent?(item)
    }

    // MARK: - Clipboard inspection

    func checkForChanges() -> Bool {
        let newCount = NSPasteboard.general.changeCount
        if newCount != currentChangeCount {
            currentChangeCount = newCount
            return true
        }
        return false
    }

    func readClipboardContent() -> String? {
        guard let text = NSPasteboard.general.string(forType: .string),
              !text.isEmpty else {
            return nil
        }
        if text.count > ClipboardItem.maxLength {
            let index = text.index(text.startIndex, offsetBy: ClipboardItem.maxLength)
            return String(text[..<index]) + ClipboardItem.truncationSuffix
        }
        return text
    }

    // MARK: - Sleep / Wake

    func systemWillSleep() {
        stopMonitoring()
    }

    func systemDidWake() {
        currentChangeCount = NSPasteboard.general.changeCount
        startMonitoring()
    }
}
