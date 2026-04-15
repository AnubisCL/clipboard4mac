import XCTest
@testable import Clipboard4Mac

final class ClipboardItemTests: XCTestCase {

    func testClipboardItemCreation() {
        let item = ClipboardItem(content: "Hello World")
        XCTAssertEqual(item.content, "Hello World")
        XCTAssertFalse(item.id.uuidString.isEmpty)
    }

    func testContentExactlyAtLimit() {
        let exactContent = String(repeating: "A", count: 5000)
        let item = ClipboardItem(content: exactContent)
        XCTAssertEqual(item.content.count, 5000)
        XCTAssertFalse(item.content.hasSuffix("[truncated]"))
    }

    func testContentOneOverLimit() {
        let overContent = String(repeating: "A", count: 5001)
        let item = ClipboardItem(content: overContent)
        XCTAssertTrue(item.content.hasSuffix("[truncated]"))
    }

    func testContentTruncation() {
        let longContent = String(repeating: "A", count: 6000)
        let item = ClipboardItem(content: longContent)
        XCTAssertTrue(item.content.hasSuffix("[truncated]"))
        XCTAssertEqual(item.content.count, 5011) // 5000 + "[truncated]".count (11)
    }

    func testContentUnderLimitNotTruncated() {
        let shortContent = "Short text"
        let item = ClipboardItem(content: shortContent)
        XCTAssertEqual(item.content, "Short text")
        XCTAssertFalse(item.content.hasSuffix("[truncated]"))
    }

    func testCodableRoundTrip() throws {
        let item = ClipboardItem(content: "Test content")
        let data = try JSONEncoder().encode(item)
        let decoded = try JSONDecoder().decode(ClipboardItem.self, from: data)
        XCTAssertEqual(decoded.content, item.content)
        XCTAssertEqual(decoded.id, item.id)
    }
}
