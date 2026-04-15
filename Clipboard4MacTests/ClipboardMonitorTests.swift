import XCTest
@testable import Clipboard4Mac

@MainActor final class ClipboardMonitorTests: XCTestCase {

    func testMonitorInitializesWithCurrentChangeCount() {
        let monitor = ClipboardMonitor()
        XCTAssertEqual(monitor.currentChangeCount, NSPasteboard.general.changeCount)
    }

    func testCheckForChangesDetectsNewContent() {
        let pasteboard = NSPasteboard.general
        // Set up initial content before creating monitor
        pasteboard.clearContents()
        pasteboard.setString("Initial \(UUID().uuidString)", forType: .string)

        let monitor = ClipboardMonitor()
        _ = monitor.checkForChanges() // sync to current state

        // Simulate new clipboard content from another source
        pasteboard.clearContents()
        pasteboard.setString("New content \(UUID().uuidString)", forType: .string)

        let detected = monitor.checkForChanges()
        XCTAssertTrue(detected)
    }

    func testCheckForChangesReturnsFalseWhenUnchanged() {
        let monitor = ClipboardMonitor()
        _ = monitor.checkForChanges()
        let detected = monitor.checkForChanges()
        XCTAssertFalse(detected)
    }

    func testTruncatesLongContent() {
        let monitor = ClipboardMonitor()
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(String(repeating: "X", count: 6000), forType: .string)
        _ = monitor.checkForChanges()

        let content = monitor.readClipboardContent()
        XCTAssertTrue(content?.hasSuffix("[truncated]") == true)
    }

    func testReturnsNilForEmptyPasteboard() {
        let monitor = ClipboardMonitor()
        NSPasteboard.general.clearContents()
        monitor.currentChangeCount = NSPasteboard.general.changeCount
        let content = monitor.readClipboardContent()
        XCTAssertNil(content)
    }

    func testSleepStopsMonitoring() {
        let monitor = ClipboardMonitor()
        monitor.startMonitoring()
        XCTAssertTrue(monitor.isMonitoring)
        monitor.systemWillSleep()
        XCTAssertFalse(monitor.isMonitoring)
    }

    func testWakeRestartsMonitoring() {
        let monitor = ClipboardMonitor()
        monitor.startMonitoring()
        monitor.systemWillSleep()
        XCTAssertFalse(monitor.isMonitoring)
        monitor.systemDidWake()
        XCTAssertTrue(monitor.isMonitoring)
    }
}
