# Clipboard4Mac Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a lightweight macOS menu bar clipboard history manager in Swift + SwiftUI that auto-records copied text, persists history to JSON files by date, and provides a searchable popover UI — all in Simplified Chinese.

**Architecture:** SwiftUI `MenuBarExtra` app with `.window` style. A background `ClipboardMonitor` polls `NSPasteboard.changeCount` every 0.5s. `HistoryStore` persists `ClipboardItem` entries to per-day JSON files under `~/Library/Application Support/Clipboard4Mac/history/`. The popover shows a searchable list; clicking an item copies it and closes the popover. Global shortcut via `NSEvent.addGlobalMonitorForEvents` with Accessibility permission handling.

**Tech Stack:** Swift 5.9, SwiftUI, Xcode 15.2, macOS 13.0+ (Ventura)

---

## File Structure

| File | Purpose |
|------|---------|
| `project.yml` | XcodeGen project definition (generates .xcodeproj) |
| `Clipboard4Mac/Clipboard4MacApp.swift` | App entry, MenuBarExtra, monitor/store wiring |
| `Clipboard4Mac/Models/ClipboardItem.swift` | Codable data model: id, content, timestamp |
| `Clipboard4Mac/Services/ClipboardMonitor.swift` | Polls changeCount, detects text changes, dedupes |
| `Clipboard4Mac/Services/HistoryStore.swift` | JSON file CRUD, retention cleanup, search |
| `Clipboard4Mac/Services/GlobalShortcutMonitor.swift` | Global hotkey via NSEvent, Accessibility handling |
| `Clipboard4Mac/Views/MenuBarView.swift` | Popover: search bar + history list + clear button |
| `Clipboard4Mac/Views/ClipboardItemRow.swift` | Single row: content preview + timestamp |
| `Clipboard4Mac/Views/SettingsView.swift` | Shortcut recorder, login toggle, clear all |
| `Clipboard4Mac/Resources/zh-Hans.lproj/Localizable.strings` | Simplified Chinese strings |
| `Clipboard4Mac/Assets.xcassets/Contents.json` | Asset catalog root |
| `Clipboard4Mac/Assets.xcassets/AppIcon.appiconset/Contents.json` | App icon placeholder |
| `Clipboard4MacTests/ClipboardItemTests.swift` | Data model tests |
| `Clipboard4MacTests/HistoryStoreTests.swift` | Persistence tests |
| `Clipboard4MacTests/ClipboardMonitorTests.swift` | Monitor logic tests |

---

### Task 1: Create Xcode Project with XcodeGen

**Files:**
- Create: `project.yml`
- Create: `Clipboard4Mac/Clipboard4MacApp.swift` (placeholder)
- Create: `Clipboard4Mac/Info.plist`
- Create: `Clipboard4Mac/Assets.xcassets/Contents.json`
- Create: `Clipboard4Mac/Assets.xcassets/AppIcon.appiconset/Contents.json`

- [ ] **Step 1: Install XcodeGen if not present**

```bash
brew install xcodegen 2>/dev/null || echo "xcodegen already installed"
xcodegen --version
```

Expected: xcodegen 2.x+

- [ ] **Step 2: Create directory structure**

```bash
cd /Users/anubis/IdeaProjects/MyGitHub/clipboard4mac
mkdir -p Clipboard4Mac/Models Clipboard4Mac/Services Clipboard4Mac/Views
mkdir -p Clipboard4Mac/Resources/zh-Hans.lproj
mkdir -p Clipboard4Mac/Assets.xcassets/AppIcon.appiconset
mkdir -p Clipboard4MacTests
```

- [ ] **Step 3: Create `project.yml`**

```yaml
name: Clipboard4Mac
options:
  bundleIdPrefix: com.clipboard4mac
  deploymentTarget:
    macOS: "13.0"
  xcodeVersion: "15.0"
  generateEmptyDirectories: true

settings:
  base:
    SWIFT_VERSION: "5.9"
    MACOSX_DEPLOYMENT_TARGET: "13.0"

targets:
  Clipboard4Mac:
    type: application
    platform: macOS
    sources:
      - Clipboard4Mac
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.clipboard4mac.app
        INFOPLIST_FILE: Clipboard4Mac/Info.plist
        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon
        CODE_SIGN_IDENTITY: "-"
        CODE_SIGN_STYLE: Automatic
        COMBINE_HIDPI_IMAGES: YES
        ENABLE_PREVIEWS: YES
        SWIFT_EMIT_LOC_STRINGS: YES
    dependencies: []

  Clipboard4MacTests:
    type: bundle.unit-test
    platform: macOS
    sources:
      - Clipboard4MacTests
    dependencies:
      - target: Clipboard4Mac
    settings:
      base:
        PRODUCT_BUNDLE_IDENTIFIER: com.clipboard4mac.tests
        CODE_SIGN_IDENTITY: "-"
```

- [ ] **Step 4: Create `Clipboard4Mac/Info.plist`**

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>LSUIElement</key>
    <true/>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh-Hans</string>
    <key>CFBundleName</key>
    <string>$(PRODUCT_NAME)</string>
    <key>CFBundleIdentifier</key>
    <string>$(PRODUCT_BUNDLE_IDENTIFIER)</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
</dict>
</plist>
```

- [ ] **Step 5: Create asset catalog files**

Create `Clipboard4Mac/Assets.xcassets/Contents.json`:
```json
{
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
```

Create `Clipboard4Mac/Assets.xcassets/AppIcon.appiconset/Contents.json`:
```json
{
  "images" : [
    {
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "16x16"
    },
    {
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "16x16"
    },
    {
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "32x32"
    },
    {
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "32x32"
    },
    {
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "128x128"
    },
    {
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "128x128"
    },
    {
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "256x256"
    },
    {
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "256x256"
    },
    {
      "idiom" : "mac",
      "scale" : "1x",
      "size" : "512x512"
    },
    {
      "idiom" : "mac",
      "scale" : "2x",
      "size" : "512x512"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
```

- [ ] **Step 6: Create placeholder app entry**

Create `Clipboard4Mac/Clipboard4MacApp.swift`:
```swift
import SwiftUI

@main
struct Clipboard4MacApp: App {
    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            Text("Hello")
        }
        .menuBarExtraStyle(.window)
    }
}
```

- [ ] **Step 7: Generate Xcode project and build**

```bash
cd /Users/anubis/IdeaProjects/MyGitHub/clipboard4mac
xcodegen generate
xcodebuild -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug build
```

Expected: BUILD SUCCEEDED

- [ ] **Step 8: Commit**

```bash
git init
git add -A
git commit -m "feat: create Xcode project skeleton with XcodeGen, LSUIElement, zh-Hans"
```

---

### Task 2: Data Model — ClipboardItem

**Files:**
- Create: `Clipboard4Mac/Models/ClipboardItem.swift`
- Create: `Clipboard4MacTests/ClipboardItemTests.swift`

- [ ] **Step 1: Write failing tests for ClipboardItem**

Create `Clipboard4MacTests/ClipboardItemTests.swift`:
```swift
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
        XCTAssertEqual(item.content.count, 5012) // 5000 + "[truncated]".count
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: FAIL — `Cannot find 'ClipboardItem' in scope`

- [ ] **Step 3: Write ClipboardItem implementation**

Create `Clipboard4Mac/Models/ClipboardItem.swift`:
```swift
import Foundation

struct ClipboardItem: Codable, Identifiable, Equatable {
    let id: UUID
    let content: String
    let timestamp: Date

    static let maxLength = 5000
    static let truncationSuffix = "[truncated]"

    init(content: String, timestamp: Date = Date(), id: UUID = UUID()) {
        self.id = id
        self.timestamp = timestamp
        if content.count > Self.maxLength {
            let index = content.index(content.startIndex, offsetBy: Self.maxLength)
            self.content = String(content[..<index]) + Self.truncationSuffix
        } else {
            self.content = content
        }
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: All 6 tests PASS

- [ ] **Step 5: Commit**

```bash
git add Clipboard4Mac/Models/ClipboardItem.swift Clipboard4MacTests/ClipboardItemTests.swift
git commit -m "feat: add ClipboardItem data model with truncation and Codable"
```

---

### Task 3: History Persistence — HistoryStore

**Files:**
- Create: `Clipboard4Mac/Services/HistoryStore.swift`
- Create: `Clipboard4MacTests/HistoryStoreTests.swift`

- [ ] **Step 1: Write failing tests for HistoryStore**

Create `Clipboard4MacTests/HistoryStoreTests.swift`:
```swift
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
        // Should be the 5 most recent
        XCTAssertEqual(items[0].content, "Item 9")
    }

    func testSearchAcrossDays() async throws {
        // Create an item for yesterday by writing directly to a yesterday file
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        let yesterdayItem = ClipboardItem(content: "Yesterday meeting notes", timestamp: yesterday)
        let yesterdayFileName = store.fileName(for: yesterday)
        let yesterdayURL = testDirectory.appendingPathComponent(yesterdayFileName)
        let yesterdayData = try JSONEncoder().encode([yesterdayItem])
        try yesterdayData.write(to: yesterdayURL, options: .atomic)

        // Create item for today
        let item2 = ClipboardItem(content: "Today shopping list")
        try await store.append(item2)

        let results = await store.search(query: "Yesterday", days: 7)
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].content, "Yesterday meeting notes")
    }

    func testSearchDaysParameterFiltersOldItems() async throws {
        // Create an item 8 days ago directly
        let oldDate = Calendar.current.date(byAdding: .day, value: -8, to: Date())!
        let oldItem = ClipboardItem(content: "Old meeting notes", timestamp: oldDate)
        let oldFileName = store.fileName(for: oldDate)
        let oldURL = testDirectory.appendingPathComponent(oldFileName)
        let oldData = try JSONEncoder().encode([oldItem])
        try oldData.write(to: oldURL, options: .atomic)

        // Create item today with same keyword
        let todayItem = ClipboardItem(content: "Today meeting notes")
        try await store.append(todayItem)

        // Search only 7 days — should NOT find the 8-day-old item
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
        // Create an old file directly (31 days ago)
        let oldDate = Calendar.current.date(byAdding: .day, value: -31, to: Date())!
        let oldFileName = store.fileName(for: oldDate)
        let oldURL = testDirectory.appendingPathComponent(oldFileName)
        let oldItem = ClipboardItem(content: "Old", timestamp: oldDate)
        let oldData = try JSONEncoder().encode([oldItem])
        try oldData.write(to: oldURL, options: .atomic)

        // Append a recent item normally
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: FAIL — `Cannot find 'HistoryStore' in scope`

- [ ] **Step 3: Write HistoryStore implementation**

Create `Clipboard4Mac/Services/HistoryStore.swift`:
```swift
import Foundation

@MainActor
@Observable
final class HistoryStore {

    private let storageDirectory: URL
    private let fileManager = FileManager.default
    private let ioQueue = DispatchQueue(label: "com.clipboard4mac.historyio", qos: .utility)

    init(storageDirectory: URL? = nil) {
        let defaultDir = Self.defaultDirectory
        self.storageDirectory = storageDirectory ?? defaultDir
    }

    private static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Clipboard4Mac/history", isDirectory: true)
    }

    // MARK: - File helpers (exposed for testing)

    func fileName(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date) + ".json"
    }

    private func todayFileName() -> String {
        fileName(for: Date())
    }

    private func fileURL(for name: String) -> URL {
        storageDirectory.appendingPathComponent(name)
    }

    private func ensureDirectoryExists() throws {
        try fileManager.createDirectory(at: storageDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Private I/O on serial queue

    private func readItems(from url: URL) -> [ClipboardItem] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([ClipboardItem].self, from: data)) ?? []
    }

    private func writeItems(_ items: [ClipboardItem], to url: URL) throws {
        let data = try JSONEncoder().encode(items)
        try data.write(to: url, options: .atomic)
    }

    // MARK: - Public API

    func append(_ item: ClipboardItem) async throws {
        try ensureDirectoryExists()
        let url = fileURL(for: todayFileName())
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            ioQueue.async {
                do {
                    var items = self.readItems(from: url)
                    items.append(item)
                    try self.writeItems(items, to: url)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func loadRecent(count: Int) async -> [ClipboardItem] {
        try? ensureDirectoryExists()
        return await withCheckedContinuation { continuation in
            ioQueue.async {
                var allItems: [ClipboardItem] = []
                let files = (try? self.fileManager.contentsOfDirectory(
                    at: self.storageDirectory, includingPropertiesForKeys: nil)) ?? []
                let sortedFiles = files.sorted { $0.lastPathComponent > $1.lastPathComponent }
                for file in sortedFiles {
                    allItems.append(contentsOf: self.readItems(from: file))
                }
                // Sort all by timestamp descending, then take `count`
                allItems.sort { $0.timestamp > $1.timestamp }
                continuation.resume(returning: Array(allItems.prefix(count)))
            }
        }
    }

    func search(query: String, days: Int = 7) async -> [ClipboardItem] {
        try? ensureDirectoryExists()
        return await withCheckedContinuation { continuation in
            ioQueue.async {
                let calendar = Calendar.current
                let cutoff = calendar.date(byAdding: .day, value: -days, to: Date())!

                let allFiles = (try? self.fileManager.contentsOfDirectory(
                    at: self.storageDirectory, includingPropertiesForKeys: nil)) ?? []
                let recentFiles = allFiles.filter { file in
                    let name = file.deletingPathExtension().lastPathComponent
                    let parts = name.components(separatedBy: "-")
                    guard parts.count == 3,
                          let year = Int(parts[0]),
                          let month = Int(parts[1]),
                          let day = Int(parts[2]) else { return false }
                    var comps = DateComponents()
                    comps.year = year; comps.month = month; comps.day = day
                    guard let fileDate = calendar.date(from: comps) else { return false }
                    return fileDate >= cutoff
                }

                var allItems: [ClipboardItem] = []
                for file in recentFiles {
                    allItems.append(contentsOf: self.readItems(from: file))
                }
                let filtered = allItems
                    .filter { $0.content.localizedCaseInsensitiveContains(query) }
                    .sorted { $0.timestamp > $1.timestamp }
                continuation.resume(returning: filtered)
            }
        }
    }

    func handleDuplicateIfNeeded(_ newItem: ClipboardItem) async -> Bool {
        try? ensureDirectoryExists()
        return await withCheckedContinuation { continuation in
            ioQueue.async {
                let url = self.fileURL(for: self.todayFileName())
                var items = self.readItems(from: url)
                guard let lastIndex = items.indices.last, items[lastIndex].content == newItem.content else {
                    continuation.resume(returning: false)
                    return
                }
                items[lastIndex] = ClipboardItem(
                    content: newItem.content,
                    timestamp: newItem.timestamp,
                    id: items[lastIndex].id
                )
                try? self.writeItems(items, to: url)
                continuation.resume(returning: true)
            }
        }
    }

    func clearToday() async throws {
        try? ensureDirectoryExists()
        let url = fileURL(for: todayFileName())
        try? fileManager.removeItem(at: url)
    }

    func clearAll() async throws {
        try? ensureDirectoryExists()
        let files = try? fileManager.contentsOfDirectory(at: storageDirectory, includingPropertiesForKeys: nil)
        files?.forEach { try? fileManager.removeItem(at: $0) }
    }

    func cleanupOldFiles(olderThanDays days: Int) async throws {
        try? ensureDirectoryExists()
        let cutoffName = fileName(for: Calendar.current.date(byAdding: .day, value: -days, to: Date())!)
        let files = try? fileManager.contentsOfDirectory(at: storageDirectory, includingPropertiesForKeys: nil)
        files?.forEach { file in
            if file.lastPathComponent < cutoffName {
                try? fileManager.removeItem(at: file)
            }
        }
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: All HistoryStore tests PASS

- [ ] **Step 5: Commit**

```bash
git add Clipboard4Mac/Services/HistoryStore.swift Clipboard4MacTests/HistoryStoreTests.swift
git commit -m "feat: add HistoryStore with JSON persistence, search, retention cleanup"
```

---

### Task 4: Clipboard Monitor

**Files:**
- Create: `Clipboard4Mac/Services/ClipboardMonitor.swift`
- Create: `Clipboard4MacTests/ClipboardMonitorTests.swift`

- [ ] **Step 1: Write failing tests for ClipboardMonitor**

Create `Clipboard4MacTests/ClipboardMonitorTests.swift`:
```swift
import XCTest
@testable import Clipboard4Mac

final class ClipboardMonitorTests: XCTestCase {

    func testMonitorInitializesWithCurrentChangeCount() {
        let monitor = ClipboardMonitor()
        XCTAssertEqual(monitor.currentChangeCount, NSPasteboard.general.changeCount)
    }

    func testCheckForChangesDetectsNewContent() {
        let monitor = ClipboardMonitor()
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        _ = monitor.checkForChanges() // sync state

        pasteboard.setString("Test content \(UUID().uuidString)", forType: .string)
        let detected = monitor.checkForChanges()
        XCTAssertTrue(detected)
    }

    func testCheckForChangesReturnsFalseWhenUnchanged() {
        let monitor = ClipboardMonitor()
        _ = monitor.checkForChanges() // sync to current state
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
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: FAIL — `Cannot find 'ClipboardMonitor' in scope`

- [ ] **Step 3: Write ClipboardMonitor implementation**

Create `Clipboard4Mac/Services/ClipboardMonitor.swift`:
```swift
import AppKit
import Foundation

@MainActor
@Observable
final class ClipboardMonitor {

    private(set) var currentChangeCount: Int
    private var timer: Timer?
    private(set) var isMonitoring = false

    var onNewContent: ((ClipboardItem) -> Void)?

    init() {
        self.currentChangeCount = NSPasteboard.general.changeCount
    }

    func startMonitoring() {
        stopMonitoring()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.tick()
        }
        isMonitoring = true
    }

    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
        isMonitoring = false
    }

    // Called on main run loop by Timer — already on @MainActor
    private func tick() {
        if checkForChanges() {
            if let content = readClipboardContent() {
                let item = ClipboardItem(content: content)
                onNewContent?(item)
            }
        }
    }

    @discardableResult
    func checkForChanges() -> Bool {
        let newCount = NSPasteboard.general.changeCount
        if newCount != currentChangeCount {
            currentChangeCount = newCount
            return true
        }
        return false
    }

    func readClipboardContent() -> String? {
        let pasteboard = NSPasteboard.general
        guard let content = pasteboard.string(forType: .string), !content.isEmpty else {
            return nil
        }
        if content.count > ClipboardItem.maxLength {
            let index = content.index(content.startIndex, offsetBy: ClipboardItem.maxLength)
            return String(content[..<index]) + ClipboardItem.truncationSuffix
        }
        return content
    }

    // MARK: - Sleep/Wake (called by NSWorkspace notifications)

    func systemWillSleep() {
        stopMonitoring()
    }

    func systemDidWake() {
        currentChangeCount = NSPasteboard.general.changeCount
        startMonitoring()
    }
}
```

- [ ] **Step 4: Run tests to verify they pass**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: All ClipboardMonitor tests PASS

- [ ] **Step 5: Commit**

```bash
git add Clipboard4Mac/Services/ClipboardMonitor.swift Clipboard4MacTests/ClipboardMonitorTests.swift
git commit -m "feat: add ClipboardMonitor with changeCount polling and sleep/wake"
```

---

### Task 5: Localization — Simplified Chinese Strings

**Files:**
- Create: `Clipboard4Mac/Resources/zh-Hans.lproj/Localizable.strings`

- [ ] **Step 1: Create the localization file**

Create `Clipboard4Mac/Resources/zh-Hans.lproj/Localizable.strings`:
```
/* Search */
"Search clipboard history" = "搜索剪贴板历史";

/* Actions */
"Clear today's history" = "清除今天的历史";
"Clear all history" = "清除所有历史";
"Copy" = "复制";

/* Settings */
"Settings" = "设置";
"Shortcut" = "快捷键";
"Click to record shortcut" = "点击此处录制快捷键";
"Login at startup" = "开机自动启动";

/* Permissions */
"Grant accessibility" = "需要辅助功能权限来使用全局快捷键";
"Open System Settings" = "打开系统设置";

/* Status */
"No history" = "暂无记录";
"Copied" = "已复制";

/* Time */
"Today" = "今天";
"Yesterday" = "昨天";

/* Shortcut recording */
"Recording..." = "录制中...";
```

- [ ] **Step 2: Verify encoding**

```bash
file Clipboard4Mac/Resources/zh-Hans.lproj/Localizable.strings
```

Expected: `UTF-8 Unicode text`

- [ ] **Step 3: Commit**

```bash
git add Clipboard4Mac/Resources/zh-Hans.lproj/Localizable.strings
git commit -m "feat: add Simplified Chinese localization strings"
```

---

### Task 6: UI — ClipboardItemRow View

**Files:**
- Create: `Clipboard4Mac/Views/ClipboardItemRow.swift`

- [ ] **Step 1: Write ClipboardItemRow**

Create `Clipboard4Mac/Views/ClipboardItemRow.swift`:
```swift
import SwiftUI

struct ClipboardItemRow: View {
    let item: ClipboardItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.content)
                .font(.system(size: 13))
                .lineLimit(2)
                .truncationMode(.tail)
            Text(item.timestamp, style: .time)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.content), \(item.timestamp.formatted(date: .omitted, time: .shortened)))")
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild build -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug
```

Expected: BUILD SUCCEEDED

- [ ] **Step 3: Commit**

```bash
git add Clipboard4Mac/Views/ClipboardItemRow.swift
git commit -m "feat: add ClipboardItemRow view with content preview and timestamp"
```

---

### Task 7: UI — MenuBarView (Main Popover)

**Files:**
- Create: `Clipboard4Mac/Views/MenuBarView.swift`

- [ ] **Step 1: Write MenuBarView**

Create `Clipboard4Mac/Views/MenuBarView.swift`:
```swift
import SwiftUI

struct MenuBarView: View {
    @State private var searchText = ""
    @State private var items: [ClipboardItem] = []
    @State private var searchResults: [ClipboardItem]?
    @State private var loadCount = 50
    @FocusState private var isSearchFocused: Bool

    let store: HistoryStore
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
                .onSubmit {
                    // Focus moves to list on Enter
                }
                .onChange(of: searchText) { _, newValue in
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
                                // Lazy-load more when reaching bottom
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
            isSearchFocused = true
            Task {
                items = await store.loadRecent(count: 50)
            }
        }
        .onKeyPress(.escape) {
            onClose()
            return .handled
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
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild build -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug
```

Expected: BUILD SUCCEEDED

- [ ] **Step 3: Commit**

```bash
git add Clipboard4Mac/Views/MenuBarView.swift
git commit -m "feat: add MenuBarView with search, lazy-load, auto-focus, escape close"
```

---

### Task 8: UI — SettingsView

**Files:**
- Create: `Clipboard4Mac/Views/SettingsView.swift`

- [ ] **Step 1: Write SettingsView**

Create `Clipboard4Mac/Views/SettingsView.swift`:
```swift
import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @AppStorage("launchAtLogin") private var launchAtLogin = false
    @AppStorage("shortcutKeyChars") private var shortcutKeyChars: String = "V"
    @AppStorage("shortcutModifiers") private var shortcutModifiers: Int = 7680 // Cmd+Option
    @State private var isRecordingShortcut = false

    private let store: HistoryStore

    init(store: HistoryStore) {
        self.store = store
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Settings")
                .font(.headline)

            // Shortcut recorder
            VStack(alignment: .leading, spacing: 4) {
                Text("Shortcut")
                    .font(.subheadline)
                Button {
                    isRecordingShortcut = true
                } label: {
                    Text(isRecordingShortcut ? "Recording..." : formatCurrentShortcut())
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                }
            }

            Divider()

            // Login at startup
            Toggle("Login at startup", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin) { _, newValue in
                    do {
                        if newValue {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                    } catch {
                        launchAtLogin.toggle()
                    }
                }

            Divider()

            // Clear all history
            Button("Clear all history", role: .destructive) {
                Task { try? await store.clearAll() }
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private func formatCurrentShortcut() -> String {
        var parts: [String] = []
        let mod = NSEvent.ModifierFlags(rawValue: UInt(shortcutModifiers))
        if mod.contains(.command) { parts.append("⌘") }
        if mod.contains(.option) { parts.append("⌥") }
        if mod.contains(.shift) { parts.append("⇧") }
        if mod.contains(.control) { parts.append("⌃") }
        parts.append(shortcutKeyChars)
        return parts.joined()
    }
}
```

Note: Shortcut recording will use `NSEvent.addLocalMonitorForEvents(matching: .keyDown)` wired in Task 10 when the global shortcut monitor is integrated. The display-only version here shows the current shortcut and provides the UI for triggering recording mode.

- [ ] **Step 2: Build to verify**

```bash
xcodebuild build -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug
```

Expected: BUILD SUCCEEDED

- [ ] **Step 3: Commit**

```bash
git add Clipboard4Mac/Views/SettingsView.swift
git commit -m "feat: add SettingsView with shortcut display, login toggle, clear all"
```

---

### Task 9: Global Shortcut Monitor with Accessibility Handling

**Files:**
- Create: `Clipboard4Mac/Services/GlobalShortcutMonitor.swift`

- [ ] **Step 1: Write GlobalShortcutMonitor**

Create `Clipboard4Mac/Services/GlobalShortcutMonitor.swift`:
```swift
import AppKit
import Foundation

@MainActor
final class GlobalShortcutMonitor {

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var keycode: UInt16 = 9 // V key
    private var modifiers: NSEvent.ModifierFlags = [.command, .option]
    private let action: () -> Void

    var isAccessibilityGranted: Bool {
        AXIsProcessTrusted()
    }

    init(action: @escaping () -> Void) {
        self.action = action
        loadShortcut()
    }

    func start() {
        guard isAccessibilityGranted else { return }
        stop()

        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return }
            if event.keyCode == self.keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == self.modifiers {
                Task { @MainActor in
                    self.action()
                }
            }
        }

        // Also monitor local events (when our app has focus)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if event.keyCode == self.keycode &&
               event.modifierFlags.intersection(.deviceIndependentFlagsMask) == self.modifiers {
                self.action()
                return nil // consume the event
            }
            return event
        }
    }

    func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    func promptAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    func updateShortcut(keycode: UInt16, modifiers: NSEvent.ModifierFlags) {
        self.keycode = keycode
        self.modifiers = modifiers
        saveShortcut()
        start() // restart with new binding
    }

    private func loadShortcut() {
        let savedKeycode = UserDefaults.standard.integer(forKey: "shortcutKeycode")
        let savedModifiers = UserDefaults.standard.integer(forKey: "shortcutModifiers")
        if savedKeycode > 0 {
            keycode = UInt16(savedKeycode)
            modifiers = NSEvent.ModifierFlags(rawValue: UInt(savedModifiers))
        }
    }

    private func saveShortcut() {
        UserDefaults.standard.set(Int(keycode), forKey: "shortcutKeycode")
        UserDefaults.standard.set(Int(modifiers.rawValue), forKey: "shortcutModifiers")
    }
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild build -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug
```

Expected: BUILD SUCCEEDED

- [ ] **Step 3: Commit**

```bash
git add Clipboard4Mac/Services/GlobalShortcutMonitor.swift
git commit -m "feat: add GlobalShortcutMonitor with Accessibility permission handling"
```

---

### Task 10: Wire Up App Entry Point

**Files:**
- Modify: `Clipboard4Mac/Clipboard4MacApp.swift`

- [ ] **Step 1: Write the complete Clipboard4MacApp**

Replace `Clipboard4Mac/Clipboard4MacApp.swift` with:
```swift
import SwiftUI

@main
struct Clipboard4MacApp: App {
    @State private var store = HistoryStore()
    @State private var monitor = ClipboardMonitor()
    private var shortcutMonitor: GlobalShortcutMonitor?

    var body: some Scene {
        MenuBarExtra("Clipboard4Mac", systemImage: "clipboard") {
            MenuBarView(
                store: store,
                onCopy: { item in
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.setString(item.content, forType: .string)
                },
                onClose: {
                    // Close the MenuBarExtra popover via NSApp
                    NSApp.keyWindow?.close()
                }
            )
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store)
        }
    }

    init() {
        // Setup happens in onAppear via .task modifier on the first view
    }

    private func setupMonitor() {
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

        // Register sleep/wake notifications
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                monitor.systemWillSleep()
            }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in
                monitor.systemDidWake()
            }
        }

        // Setup global shortcut
        shortcutMonitor = GlobalShortcutMonitor {
            // Toggle popover by simulating menu bar button click
            togglePopover()
        }
        shortcutMonitor?.start()

        // Prompt for Accessibility if needed (first launch)
        if !(shortcutMonitor?.isAccessibilityGranted ?? false) {
            // The monitor.start() already returned early if no permission.
            // User can still click menu bar icon. Accessibility prompt is optional.
        }

        // Cleanup old files on launch
        Task {
            try? await store.cleanupOldFiles(olderThanDays: 30)
        }
    }

    private func togglePopover() {
        // MenuBarExtra(.window) doesn't support programmatic toggle directly.
        // Workaround: find the status bar button and simulate a click.
        if let window = NSApp.windows.first(where: { $0.isVisible && $0.level == .statusBar }) {
            window.close()
        } else {
            // Find the NSStatusBarButton and click it
            for window in NSApp.windows where window.title == "Clipboard4Mac" {
                window.makeKeyAndOrderFront(nil)
                return
            }
            // Fallback: post a notification that the MenuBarView can observe
            NotificationCenter.default.post(name: .togglePopover, object: nil)
        }
    }
}

extension Notification.Name {
    static let togglePopover = Notification.Name("com.clipboard4mac.togglePopover")
}
```

- [ ] **Step 2: Build to verify**

```bash
xcodebuild build -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -configuration Debug
```

Expected: BUILD SUCCEEDED

- [ ] **Step 3: Manual test**

```bash
# Run the app
open build/Debug/Clipboard4Mac.app
```

Test checklist:
1. Menu bar clipboard icon appears
2. No Dock icon (LSUIElement)
3. Copy text from any app → click menu bar icon → text appears
4. Copy same text twice → only one entry (timestamp updated)
5. Copy different text → new entry added
6. Search → results filtered
7. Click item → text copied, popover closes
8. Escape → popover closes
9. Cmd+Option+V → popover toggles (requires Accessibility permission)

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: wire up app with monitor, store, global shortcut, and MenuBarExtra"
```

---

### Task 11: Final Integration & Polish

**Files:**
- All files (review pass)

- [ ] **Step 1: Run full test suite**

```bash
xcodebuild test -project Clipboard4Mac.xcodeproj -scheme Clipboard4Mac -destination 'platform=macOS'
```

Expected: All tests PASS

- [ ] **Step 2: Full manual test**

1. Launch → menu bar icon, no Dock icon
2. Copy text → appears in history
3. Duplicate → deduped
4. Search → filtered
5. Click → copied, popover closes
6. Escape → closes
7. Cmd+Option+V → toggle
8. Clear today → today removed
9. Settings → login toggle
10. Settings → clear all
11. Sleep/wake → monitoring resumes

- [ ] **Step 3: Fix any issues found during manual testing**

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "feat: final integration and polish"
```
