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
