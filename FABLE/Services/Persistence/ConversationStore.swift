import Foundation

/// Versioned persistence container for atomic disk storage and schema migrations.
private struct PersistedDatabase: Codable {
    let schemaVersion: Int
    var conversations: [Conversation]
    var workItems: [WorkItem]
    var activeConversationId: UUID?
}

/// Legacy v1 message structure for one-time migration from UserDefaults.
private struct LegacyChatMessageV1: Codable {
    let id: UUID
    let text: String
    let isUser: Bool
}

protocol ConversationStoring {
    func loadState() -> (conversations: [Conversation], workItems: [WorkItem], activeConversationId: UUID?)
    func saveState(conversations: [Conversation], workItems: [WorkItem], activeConversationId: UUID?) throws
    func clearAll() throws
}

final class ConversationStore: ConversationStoring {
    private static let currentSchemaVersion = 2
    private static let legacyUserDefaultsKey = "fable.chat.messages.v1"

    private let fileManager: FileManager
    private let databaseURL: URL
    private let legacyDefaults: UserDefaults
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(
        baseDirectory: URL? = nil,
        fileManager: FileManager = .default,
        legacyDefaults: UserDefaults = .standard
    ) {
        self.fileManager = fileManager
        self.legacyDefaults = legacyDefaults

        let directory: URL
        if let baseDirectory {
            directory = baseDirectory
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            directory = appSupport.appendingPathComponent("FABLE", isDirectory: true)
        }
        try? fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        self.databaseURL = directory.appendingPathComponent("fable_store_v2.json")

        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec
    }

    func loadState() -> (conversations: [Conversation], workItems: [WorkItem], activeConversationId: UUID?) {
        if let data = try? Data(contentsOf: databaseURL),
           var db = try? decoder.decode(PersistedDatabase.self, from: data) {
            db.conversations = Self.recoverInterruptedRequests(in: db.conversations)
            return (db.conversations, db.workItems, db.activeConversationId)
        }

        // Attempt one-time migration from legacy v1 UserDefaults storage
        if let legacyData = legacyDefaults.data(forKey: Self.legacyUserDefaultsKey),
           let legacyMessages = try? JSONDecoder().decode([LegacyChatMessageV1].self, from: legacyData),
           !legacyMessages.isEmpty {
            let conversationId = UUID()
            let baseDate = Date()
            let migrated: [ChatMessage] = legacyMessages.enumerated().map { index, item in
                ChatMessage(
                    id: item.id,
                    conversationId: conversationId,
                    role: item.isUser ? .user : .assistant,
                    content: item.text,
                    createdAt: baseDate.addingTimeInterval(Double(index)),
                    status: .completed
                )
            }
            let conversation = Conversation(
                id: conversationId,
                title: "Previous Chat",
                createdAt: baseDate,
                updatedAt: Date(),
                messages: migrated
            )
            try? saveState(conversations: [conversation], workItems: [], activeConversationId: conversationId)
            legacyDefaults.removeObject(forKey: Self.legacyUserDefaultsKey)
            return ([conversation], [], conversationId)
        }

        return ([], [], nil)
    }

    func saveState(conversations: [Conversation], workItems: [WorkItem], activeConversationId: UUID?) throws {
        let payload = PersistedDatabase(
            schemaVersion: Self.currentSchemaVersion,
            conversations: conversations,
            workItems: workItems,
            activeConversationId: activeConversationId
        )
        let data = try encoder.encode(payload)
        let parentDir = databaseURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: parentDir, withIntermediateDirectories: true)
        // Atomic write prevents corruption if the app terminates unexpectedly
        try data.write(to: databaseURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    func clearAll() throws {
        if fileManager.fileExists(atPath: databaseURL.path) {
            try fileManager.removeItem(at: databaseURL)
        }
    }

    /// Any message still marked in-flight after an app crash or forced quit
    /// is transitioned to `.failed` so the user can retry without getting stuck.
    private static func recoverInterruptedRequests(in conversations: [Conversation]) -> [Conversation] {
        conversations.map { conv in
            var updated = conv
            updated.messages = conv.messages.map { msg in
                var copy = msg
                if copy.status.isInFlight {
                    copy.status = .failed
                    if copy.errorMessage == nil {
                        copy.errorMessage = "Request was interrupted when FABLE closed. Tap Retry to send again."
                    }
                }
                return copy
            }
            return updated
        }
    }
}
