import Foundation

enum WorkItemCategory: String, Codable, CaseIterable, Equatable {
    case note = "Note"
    case document = "Document"
    case task = "Task"
    case snippet = "Snippet"\n    case outreach = "Outreach"\n    case research = "Research"
}

struct WorkItem: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var body: String
    var category: WorkItemCategory
    var createdAt: Date
    var updatedAt: Date
    var sourceConversationId: UUID?
    var attachmentRelativePath: String?

    init(
        id: UUID = UUID(),
        title: String,
        body: String,
        category: WorkItemCategory = .note,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        sourceConversationId: UUID? = nil,
        attachmentRelativePath: String? = nil
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.category = category
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.sourceConversationId = sourceConversationId
        self.attachmentRelativePath = attachmentRelativePath
    }
}
