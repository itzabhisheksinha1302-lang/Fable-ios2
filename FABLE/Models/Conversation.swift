import Foundation

enum ConversationMode: String, Codable, CaseIterable, Equatable {
    case chat
    case task

    var title: String {
        switch self {
        case .chat: return "Chat"
        case .task: return "Task"
        }
    }
}

struct Conversation: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var isPinned: Bool
    var isLocked: Bool
    var isTemporary: Bool
    var mode: ConversationMode
    var draftText: String
    var messages: [ChatMessage]

    init(
        id: UUID = UUID(),
        title: String = "New Chat",
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        isPinned: Bool = false,
        isLocked: Bool = false,
        isTemporary: Bool = false,
        mode: ConversationMode = .chat,
        draftText: String = "",
        messages: [ChatMessage] = []
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isPinned = isPinned
        self.isLocked = isLocked
        self.isTemporary = isTemporary
        self.mode = mode
        self.draftText = draftText
        self.messages = messages
    }

    var allAttachments: [AttachmentItem] {
        messages.flatMap { $0.attachments }
    }
}
