import Foundation
import Combine

@MainActor final class HistoryStore: ObservableObject {

    private let storageDirectory: URL
    private let ioQueue = DispatchQueue(label: "com.clipboard4mac.historyio", qos: .userInitiated)
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(storageDirectory: URL? = nil) {
        if let storageDirectory {
            self.storageDirectory = storageDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            self.storageDirectory = appSupport
                .appendingPathComponent("Clipboard4Mac")
                .appendingPathComponent("history")
        }
    }

    // MARK: - Public helpers

    func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date) + ".json"
    }

    // MARK: - Core operations

    func append(_ item: ClipboardItem) async throws {
        let dir = storageDirectory
        let url = fileURL(for: item.timestamp)
        try ensureDirectoryExists(dir)

        let existing: [ClipboardItem] = await readItems(from: url)
        var updated = existing
        updated.append(item)
        try await writeItems(updated, to: url)
    }

    func loadRecent(count: Int) async -> [ClipboardItem] {
        let dir = storageDirectory
        let files = historyFiles(in: dir)
        var allItems: [ClipboardItem] = []
        for file in files {
            let items = await readItems(from: file)
            allItems.append(contentsOf: items)
        }
        allItems.sort { $0.timestamp > $1.timestamp }
        return Array(allItems.prefix(count))
    }

    func search(query: String, days: Int = 7) async -> [ClipboardItem] {
        let dir = storageDirectory
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let files = historyFiles(in: dir).filter { url in
            guard let fileDate = dateFromFileName(url.lastPathComponent) else { return false }
            return fileDate >= cutoff
        }

        var results: [ClipboardItem] = []
        for file in files {
            let items = await readItems(from: file)
            let matching = items.filter { $0.content.localizedCaseInsensitiveContains(query) }
            results.append(contentsOf: matching)
        }
        results.sort { $0.timestamp > $1.timestamp }
        return results
    }

    func handleDuplicateIfNeeded(_ newItem: ClipboardItem) async -> Bool {
        let url = fileURL(for: Date())
        let items = await readItems(from: url)
        guard let lastIndex = items.indices.last, items[lastIndex].content == newItem.content else {
            return false
        }
        // Update timestamp of the last item — replace with new item keeping same id
        var updated = items
        updated[lastIndex] = ClipboardItem(
            content: newItem.content,
            timestamp: newItem.timestamp,
            id: items[lastIndex].id
        )
        try? await writeItems(updated, to: url)
        return true
    }

    func clearToday() async throws {
        let url = fileURL(for: Date())
        try await writeItems([], to: url)
    }

    func clearAll() async throws {
        let dir = storageDirectory
        let files = historyFiles(in: dir)
        for file in files {
            try? FileManager.default.removeItem(at: file)
        }
    }

    func cleanupOldFiles(olderThanDays days: Int) async throws {
        let dir = storageDirectory
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let files = historyFiles(in: dir)
        for file in files {
            guard let fileDate = dateFromFileName(file.lastPathComponent) else { continue }
            if fileDate < cutoff {
                try FileManager.default.removeItem(at: file)
            }
        }
    }

    // MARK: - Private helpers

    private func todayFileName() -> String {
        return fileName(for: Date())
    }

    private func fileURL(for date: Date) -> URL {
        return storageDirectory.appendingPathComponent(fileName(for: date))
    }

    private func ensureDirectoryExists(_ directory: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func historyFiles(in directory: URL) -> [URL] {
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return []
        }
        return files.filter { $0.pathExtension == "json" }
    }

    private func readItems(from url: URL) async -> [ClipboardItem] {
        await withCheckedContinuation { continuation in
            ioQueue.async {
                guard let data = try? Data(contentsOf: url) else {
                    continuation.resume(returning: [])
                    return
                }
                let items = (try? self.decoder.decode([ClipboardItem].self, from: data)) ?? []
                continuation.resume(returning: items)
            }
        }
    }

    private func writeItems(_ items: [ClipboardItem], to url: URL) async throws {
        let dir = storageDirectory
        try ensureDirectoryExists(dir)
        let data = try encoder.encode(items)
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            ioQueue.async {
                try? data.write(to: url, options: .atomic)
                continuation.resume(returning: ())
            }
        }
    }

    private func dateFromFileName(_ name: String) -> Date? {
        // Expects "yyyy-MM-dd.json"
        let base = name.replacingOccurrences(of: ".json", with: "")
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: base)
    }
}
