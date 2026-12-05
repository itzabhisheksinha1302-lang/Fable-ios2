import SwiftUI

/// Floating Liquid Glass dropdown menu anchored under the top-right ':' button,
/// matching the hand-drawn mockup: chat name, Share, Pin, Lock chat,
/// Uploaded files, Find in chat, Delete.
struct ChatMenuPopoverView: View {
    let chatTitle: String
    let isPinned: Bool
    let isLocked: Bool
    let onRename: () -> Void
    let onShare: () -> Void
    let onTogglePin: () -> Void
    let onToggleLock: () -> Void
    let onUploadedFiles: () -> Void
    let onFindInChat: () -> Void
    let onClearHistory: () -> Void
    let onDelete: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: onRename) {
                HStack(spacing: 8) {
                    Text(chatTitle)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "pencil")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
            }
            .buttonStyle(FablePressStyle())
            .accessibilityLabel("Rename chat \(chatTitle)")

            Divider().opacity(0.35).padding(.vertical, 2)

            menuRow(title: "Share", symbol: "square.and.arrow.up", action: onShare)
            menuRow(title: isPinned ? "Unpin" : "Pin", symbol: isPinned ? "pin.slash" : "pin", action: onTogglePin)
            menuRow(title: isLocked ? "Unlock chat" : "Lock chat", symbol: isLocked ? "lock.open" : "lock", action: onToggleLock)
            menuRow(title: "Uploaded files", symbol: "paperclip", action: onUploadedFiles)
            menuRow(title: "Find in chat", symbol: "magnifyingglass", action: onFindInChat)
            menuRow(title: "Clear history", symbol: "eraser", action: onClearHistory)

            Divider().opacity(0.35).padding(.vertical, 2)

            menuRow(title: "Delete", symbol: "trash", destructive: true, action: onDelete)
        }
        .padding(10)
        .frame(width: 226)
        .fableGlass(radius: 24)
    }

    private func menuRow(
        title: String,
        symbol: String,
        destructive: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 20)
                Text(title)
                    .font(.system(size: 14.5, weight: .medium))
                Spacer()
            }
            .foregroundColor(destructive ? .red : .primary)
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(FablePressStyle())
        .accessibilityLabel(title)
    }
}
