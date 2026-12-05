import Foundation
import UIKit

enum AttachmentError: LocalizedError {
    case fileTooLarge(maxBytes: Int64)
    case fileNotAccessible
    case storageFailed(String)

    var errorDescription: String? {
        switch self {
        case .fileTooLarge(let maxBytes):
            let formatted = ByteCountFormatter.string(fromByteCount: maxBytes, countStyle: .file)
            return "Selected file exceeds the \(formatted) limit."
        case .fileNotAccessible:
            return "Could not access the selected file."
        case .storageFailed(let reason):
            return "Could not store attachment: \(reason)"
        }
    }
}

final class AttachmentManager {
    static let maxDocumentBytes: Int64 = 12 * 1024 * 1024

    private let fileManager: FileManager
    let attachmentsDirectory: URL

    init(baseDirectory: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager
        let root: URL
        if let baseDirectory {
            root = baseDirectory
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            root = appSupport.appendingPathComponent("FABLE/Attachments", isDirectory: true)
        }
        self.attachmentsDirectory = root
        try? fileManager.createDirectory(at: root, withIntermediateDirectories: true)
    }

    func fileURL(for item: AttachmentItem) -> URL {
        attachmentsDirectory.appendingPathComponent(item.storedRelativePath)
    }

    func storeImage(_ image: UIImage, suggestedName: String? = nil) throws -> AttachmentItem {
        let processed = try ImageProcessor.process(image)
        let id = UUID()
        let fileName = suggestedName ?? "IMG_\(String(id.uuidString.prefix(8))).jpg"
        let relativePath = "\(id.uuidString).jpg"
        let destination = attachmentsDirectory.appendingPathComponent(relativePath)

        do {
            try fileManager.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)
            try processed.jpegData.write(to: destination, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
        } catch {
            throw AttachmentError.storageFailed(error.localizedDescription)
        }

        return AttachmentItem(
            id: id,
            fileName: fileName,
            kind: .image,
            mimeType: "image/jpeg",
            fileSizeBytes: Int64(processed.jpegData.count),
            storedRelativePath: relativePath,
            imageWidth: processed.width,
            imageHeight: processed.height,
            extractedText: nil,
            extractionNote: "Compressed locally (\(processed.width)×\(processed.height)). Image understanding requires a multimodal backend."
        )
    }

    func importDocument(from securityScopedURL: URL) throws -> AttachmentItem {
        let accessed = securityScopedURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { securityScopedURL.stopAccessingSecurityScopedResource() }
        }

        let values = try? securityScopedURL.resourceValues(forKeys: [.fileSizeKey])
        let fileSize = Int64(values?.fileSize ?? 0)
        if fileSize > Self.maxDocumentBytes {
            throw AttachmentError.fileTooLarge(maxBytes: Self.maxDocumentBytes)
        }

        let id = UUID()
        let originalName = securityScopedURL.lastPathComponent
        let ext = securityScopedURL.pathExtension.isEmpty ? "dat" : securityScopedURL.pathExtension.lowercased()
        let relativePath = "\(id.uuidString).\(ext)"
        let destination = attachmentsDirectory.appendingPathComponent(relativePath)

        do {
            try fileManager.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            try fileManager.copyItem(at: securityScopedURL, to: destination)
        } catch {
            throw AttachmentError.fileNotAccessible
        }

        let actualSize = (try? fileManager.attributesOfItem(atPath: destination.path)[.size] as? Int64) ?? fileSize
        if actualSize > Self.maxDocumentBytes {
            try? fileManager.removeItem(at: destination)
            throw AttachmentError.fileTooLarge(maxBytes: Self.maxDocumentBytes)
        }

        do {
            let extracted = try DocumentExtractor.extract(from: destination)
            return AttachmentItem(
                id: id,
                fileName: originalName,
                kind: extracted.kind,
                mimeType: extracted.mimeType,
                fileSizeBytes: actualSize,
                storedRelativePath: relativePath,
                pageCount: extracted.pageCount,
                extractedText: extracted.extractedText,
                extractionNote: extracted.note
            )
        } catch {
            // Keep file stored only if readable; otherwise clean up temp copy and rethrow clear reason
            try? fileManager.removeItem(at: destination)
            throw error
        }
    }

    func removeAttachment(_ item: AttachmentItem) {
        let url = fileURL(for: item)
        try? fileManager.removeItem(at: url)
    }

    func removeAllAttachments() {
        try? fileManager.removeItem(at: attachmentsDirectory)
        try? fileManager.createDirectory(at: attachmentsDirectory, withIntermediateDirectories: true)
    }

    /// Removes orphaned files on disk that are no longer referenced by any conversation or work item.
    func cleanupOrphanedFiles(referencedPaths: Set<String>) {
        guard let contents = try? fileManager.contentsOfDirectory(atPath: attachmentsDirectory.path) else {
            return
        }
        for fileName in contents where !referencedPaths.contains(fileName) {
            let url = attachmentsDirectory.appendingPathComponent(fileName)
            try? fileManager.removeItem(at: url)
        }
    }
}
