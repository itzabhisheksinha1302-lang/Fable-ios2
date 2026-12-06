import Foundation

enum ConversationExporter {
    static func markdown(for conversation: Conversation) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short

        var lines: [String] = [
            "# \(conversation.title)",
            "Exported from FABLE · \(formatter.string(from: Date()))",
            ""
        ]

        for message in conversation.messages {
            let roleLabel: String
            switch message.role {
            case .user: roleLabel = "You"
            case .assistant: roleLabel = "FABLE"
            case .system: roleLabel = "System"
            }
            lines.append("### \(roleLabel) (\(formatter.string(from: message.createdAt)))")
            if !message.attachments.isEmpty {
                let names = message.attachments.map { "\($0.fileName) (\($0.formattedSize))" }.joined(separator: ", ")
                lines.append("_Attachments: \(names)_")
            }
            lines.append(message.content)
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
