import SwiftUI

struct ClipboardItemRow: View {
    let item: ClipboardItem

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.content)
                .font(.system(size: 13))
                .lineLimit(2)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
            Text(item.timestamp, style: .time)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .tooltip(item.content)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(item.content), \(item.timestamp.formatted(date: .omitted, time: .shortened)))")
    }
}

// Tooltip via NSView — works on macOS 13+
extension View {
    func tooltip(_ text: String) -> some View {
        self.background(TooltipView(text: text))
    }
}

private struct TooltipView: NSViewRepresentable {
    let text: String

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        view.toolTip = text
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        nsView.toolTip = text
    }
}
