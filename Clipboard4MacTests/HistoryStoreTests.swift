import XCTest
@testable import Clipboard4Mac

final class HistoryStoreTests: XCTestCase {

    var store: HistoryStore!
    var testDirectory: URL!

    override func setUp() async throws {
        testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
        store = await HistoryStore(storageDirectory: testDirectory)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: testDirectory)
    }

    func testAppendCreatesDailyFile() async throws {
        let item = ClipboardItem(content: "Test")
        try await store.append(item)
        let files = try FileManager.default.contentsOfDirectory(at: testDirectory, includingPropertiesForKeys: nil)
        XCTAssertEqual(files.count, 1)
        XCTAssertTrue(files[0].lastPathComponent.hasSuffix(".json"))
    }

    func testLoadReturnsItemsNewestFirst() async throws {
        let item1 = ClipboardItem(content: "First", timestamp: Date().addingTimeInterval(-10))
        let item2 = ClipboardItem(content: "Second", timestamp: Date())
        try await store.append(item1)
        try await store.append(item2)
        let items = await store.loadRecent(count: 10)
        XCTAssertEqual(items.count, 2)
        XCTAssertEqual(items[0].content, "Second") // newest first
        XCTAssertEqual(items[1].content, "First")
    }

    func testLoadRespectsCountLimit() async throws {
        for i in 0..<10 {
            let item = ClipboardItem(content: "Item \(i)")
            try await store.append(item)
        }
        let items = await store.loadRecent(count: 5)
        XCTAssertEqual(items.count, 5)
        XCTAssertEqual(items[0].content, "Item 9")
    }

    func testSearchAcrossDays() async throws {
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayItem = ClipboardItem(content: "Yesterday meeting notes", timestamp: yesterday)
        let yesterdayFileName = await store.fileName(for: yesterday)
        let yesterdayURL = testDirectory.appendingPathComponent(yesterdayFileName)
        let yesterdayData = try JSONEncoder().encode([yesterdayItem])
        try yesterdayData.write(to: yesterdayURL, options: .atomic)

        let item2 = ClipboardItem(content: "Today shopping list")
        try await store.append(item2)

        let results = await store.search(query: "Yesterday", days: 7)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].content, "Yesterday meeting notes")
    }

    func testSearchDaysParameterFiltersOldItems() async throws {
        let oldDate = Calendar.current.date(byAdding: .day, value: -8, to: Date())!
        let oldItem = ClipboardItem(content: "Old meeting notes", timestamp: oldDate)
        let oldFileName = await store.fileName(for: oldDate)
        let oldURL = testDirectory.appendingPathComponent(oldFileName)
        let oldData = try JSONEncoder().encode([oldItem])
        try oldData.write(to: oldURL, options: .atomic)

        let todayItem = ClipboardItem(content: "Today meeting notes")
        try await store.append(todayItem)

        let results = await store.search(query: "meeting", days: 7)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].content, "Today meeting notes")
    }

    func testClearToday() async throws {
        let item = ClipboardItem(content: "To be cleared")
        try await store.append(item)
        try await store.clearToday()
        let items = await store.loadRecent(count: 10)
        XCTAssertTrue(items.isEmpty)
    }

    func testClearAll() async throws {
        try await store.append(ClipboardItem(content: "A"))
        try await store.append(ClipboardItem(content: "B"))
        try await store.clearAll()
        let items = await store.loadRecent(count: 10)
        XCTAssertTrue(items.isEmpty)
    }

    func testCleanupOlderThan30Days() async throws {
        let oldDate = Calendar.current.date(byAdding: .day, value: -31, to: Date())!
        let oldFileName = await store.fileName(for: oldDate)
        let oldURL = testDirectory.appendingPathComponent(oldFileName)
        let oldItem = ClipboardItem(content: "Old", timestamp: oldDate)
        let oldData = try JSONEncoder().encode([oldItem])
        try oldData.write(to: oldURL, options: .atomic)

        try await store.append(ClipboardItem(content: "Recent"))

        try await store.cleanupOldFiles(olderThanDays: 30)

        let items = await store.loadRecent(count: 10)
        XCTAssertEqual(items.count, 1)
        XCTAssertEqual(items[0].content, "Recent")
    }

    func testDuplicateDetection() async throws {
        let item1 = ClipboardItem(content: "Same content")
        try await store.append(item1)

        let handled = await store.handleDuplicateIfNeeded(ClipboardItem(content: "Same content"))
        XCTAssertTrue(handled)

        let items = await store.loadRecent(count: 10)
        XCTAssertEqual(items.count, 1)
    }

    func testNonConsecutiveNotDeduped() async throws {
        try await store.append(ClipboardItem(content: "A"))
        try await store.append(ClipboardItem(content: "B"))
        let handled = await store.handleDuplicateIfNeeded(ClipboardItem(content: "A"))
        XCTAssertFalse(handled)
    }
}
