import Foundation

enum AttachmentKind: String, Codable, Equatable {
    case image
    case pdf
    case text
    case docx
    case unsupported
}

struct AttachmentItem: Identifiable, Codable, Equatable {
    let id: UUID
    let fileName: String
    let kind: AttachmentKind
    let mimeType: String
    let fileSizeBytes: Int64
    /// Relative path inside FABLE's Application Support/Attachments directory
    let storedRelativePath: String
    let createdAt: Date
    var pageCount: Int?
    var imageWidth: Int?
    var imageHeight: Int?
    var extractedText: String?
    var extractionNote: String?

    init(
        id: UUID = UUID(),
        fileName: String,
        kind: AttachmentKind,
        mimeType: String,
        fileSizeBytes: Int64,
        storedRelativePath: String,
        createdAt: Date = Date(),
        pageCount: Int? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        extractedText: String? = nil,
        extractionNote: String? = nil
    ) {
        self.id = id
        self.fileName = fileName
        self.kind = kind
        self.mimeType = mimeType
        self.fileSizeBytes = fileSizeBytes
        self.storedRelativePath = storedRelativePath
        self.createdAt = createdAt
        self.pageCount = pageCount
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.extractedText = extractedText
        self.extractionNote = extractionNote
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}
