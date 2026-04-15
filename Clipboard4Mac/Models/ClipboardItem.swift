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
