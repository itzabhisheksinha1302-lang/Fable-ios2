import Foundation
import PDFKit
import Compression

struct DocumentExtractionResult: Equatable {
    let kind: AttachmentKind
    let mimeType: String
    let extractedText: String?
    let pageCount: Int?
    let note: String?
}

enum DocumentExtractionError: LocalizedError, Equatable {
    case unreadableFile
    case passwordProtectedPDF
    case emptyDocument
    case unsupportedFormat(String)

    var errorDescription: String? {
        switch self {
        case .unreadableFile:
            return "Could not read the selected file."
        case .passwordProtectedPDF:
            return "This PDF is password-protected and cannot be read."
        case .emptyDocument:
            return "No readable text was found in this document."
        case .unsupportedFormat(let ext):
            return "File format '.\(ext)' is not supported for text extraction. Supported formats: PDF, TXT, MD, JSON, CSV, and DOCX."
        }
    }
}

/// Native, zero-dependency document parser supporting PDF (PDFKit),
/// plain text formats (TXT/MD/JSON/CSV/Swift), and DOCX (ZIP + XMLParser).
enum DocumentExtractor {
    static let maxExtractedCharacters = 16_000

    static func extract(from fileURL: URL) throws -> DocumentExtractionResult {
        let ext = fileURL.pathExtension.lowercased()
        switch ext {
        case "pdf":
            return try extractPDF(from: fileURL)
        case "txt", "md", "markdown", "json", "csv", "log", "swift", "py", "js", "html", "xml":
            return try extractPlainText(from: fileURL, ext: ext)
        case "docx":
            return try extractDOCX(from: fileURL)
        default:
            throw DocumentExtractionError.unsupportedFormat(ext.isEmpty ? "unknown" : ext)
        }
    }

    private static func extractPDF(from url: URL) throws -> DocumentExtractionResult {
        guard let document = PDFDocument(url: url) else {
            throw DocumentExtractionError.unreadableFile
        }
        if document.isLocked {
            throw DocumentExtractionError.passwordProtectedPDF
        }
        let pageCount = document.pageCount
        var parts: [String] = []
        var totalChars = 0

        for index in 0..<pageCount {
            guard let page = document.page(at: index),
                  let text = page.string?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                continue
            }
            parts.append(text)
            totalChars += text.count
            if totalChars >= maxExtractedCharacters {
                break
            }
        }

        let joined = String(parts.joined(separator: "\n\n").prefix(maxExtractedCharacters))
        let note: String? = joined.isEmpty
            ? "PDF has \(pageCount) page(s), but contains no selectable text (it may be scanned images)."
            : (totalChars >= maxExtractedCharacters ? "Extracted first \(maxExtractedCharacters) characters from \(pageCount) pages." : "Extracted text from \(pageCount) page(s).")

        return DocumentExtractionResult(
            kind: .pdf,
            mimeType: "application/pdf",
            extractedText: joined.isEmpty ? nil : joined,
            pageCount: pageCount,
            note: note
        )
    }

    private static func extractPlainText(from url: URL, ext: String) throws -> DocumentExtractionResult {
        guard let data = try? Data(contentsOf: url) else {
            throw DocumentExtractionError.unreadableFile
        }
        let text = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .isoLatin1)
        guard let text else {
            throw DocumentExtractionError.unreadableFile
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw DocumentExtractionError.emptyDocument
        }
        let clipped = String(trimmed.prefix(maxExtractedCharacters))
        let note = trimmed.count > maxExtractedCharacters
            ? "Extracted first \(maxExtractedCharacters) characters."
            : nil
        let mime = ext == "json" ? "application/json" : (ext == "csv" ? "text/csv" : "text/plain")
        return DocumentExtractionResult(
            kind: .text,
            mimeType: mime,
            extractedText: clipped,
            pageCount: nil,
            note: note
        )
    }

    /// Reads `word/document.xml` from a standard OOXML `.docx` ZIP archive using
    /// Apple's native Compression framework (raw DEFLATE) and Foundation XMLParser.
    private static func extractDOCX(from url: URL) throws -> DocumentExtractionResult {
        guard let archiveData = try? Data(contentsOf: url) else {
            throw DocumentExtractionError.unreadableFile
        }
        guard let xmlData = MinimalZipReader.extractEntry(named: "word/document.xml", from: archiveData) else {
            return DocumentExtractionResult(
                kind: .docx,
                mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                extractedText: nil,
                pageCount: nil,
                note: "Could not locate word/document.xml inside this DOCX file."
            )
        }
        let parser = DOCXTextXMLParser()
        let extracted = parser.parse(data: xmlData).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !extracted.isEmpty else {
            throw DocumentExtractionError.emptyDocument
        }
        let clipped = String(extracted.prefix(maxExtractedCharacters))
        let note = extracted.count > maxExtractedCharacters
            ? "Extracted first \(maxExtractedCharacters) characters from DOCX."
            : "Extracted DOCX document text."
        return DocumentExtractionResult(
            kind: .docx,
            mimeType: "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            extractedText: clipped,
            pageCount: nil,
            note: note
        )
    }
}

/// Minimal local-header ZIP entry reader supporting Stored (0) and Deflate (8) entries.
private enum MinimalZipReader {
    static func extractEntry(named targetName: String, from data: Data) -> Data? {
        let bytes = [UInt8](data)
        let count = bytes.count
        var offset = 0

        while offset + 30 <= count {
            // Local file header signature: 0x04034b50
            guard bytes[offset] == 0x50,
                  bytes[offset + 1] == 0x4B,
                  bytes[offset + 2] == 0x03,
                  bytes[offset + 3] == 0x04 else {
                break
            }

            let compressionMethod = readUInt16(bytes, offset + 8)
            let compressedSize = Int(readUInt32(bytes, offset + 18))
            let uncompressedSize = Int(readUInt32(bytes, offset + 22))
            let nameLength = Int(readUInt16(bytes, offset + 26))
            let extraLength = Int(readUInt16(bytes, offset + 28))

            let nameStart = offset + 30
            let dataStart = nameStart + nameLength + extraLength
            guard dataStart <= count else { break }

            let nameSlice = bytes[nameStart..<(nameStart + nameLength)]
            let entryName = String(bytes: nameSlice, encoding: .utf8) ?? ""

            // Handle data descriptor case if compressedSize == 0
            let entryEnd = dataStart + compressedSize
            guard entryEnd <= count else { break }

            if entryName == targetName {
                let rawPayload = Data(bytes[dataStart..<entryEnd])
                if compressionMethod == 0 {
                    return rawPayload
                } else if compressionMethod == 8 {
                    return inflateRawDeflate(rawPayload, expectedSize: max(uncompressedSize, rawPayload.count * 4))
                }
                return nil
            }

            offset = entryEnd
        }
        return nil
    }

    private static func readUInt16(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readUInt32(_ bytes: [UInt8], _ offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    private static func inflateRawDeflate(_ compressed: Data, expectedSize: Int) -> Data? {
        let bufferSize = min(max(expectedSize, 65_536), 8 * 1024 * 1024)
        let destinationBuffer = UnsafeMutablePointer<UInt8>.allocate(capacity: bufferSize)
        defer { destinationBuffer.deallocate() }

        let decodedCount: Int = compressed.withUnsafeBytes { rawBuffer in
            guard let srcPtr = rawBuffer.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(
                destinationBuffer,
                bufferSize,
                srcPtr,
                compressed.count,
                nil,
                COMPRESSION_ZLIB
            )
        }
        guard decodedCount > 0 else { return nil }
        return Data(bytes: destinationBuffer, count: decodedCount)
    }
}

private final class DOCXTextXMLParser: NSObject, XMLParserDelegate {
    private var output = ""
    private var capturingText = false

    func parse(data: Data) -> String {
        output = ""
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
        return output
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        if elementName == "w:t" || elementName == "t" {
            capturingText = true
        } else if elementName == "w:tab" || elementName == "tab" {
            output.append("\t")
        } else if elementName == "w:br" || elementName == "br" {
            output.append("\n")
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if capturingText {
            output.append(string)
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "w:t" || elementName == "t" {
            capturingText = false
        } else if elementName == "w:p" || elementName == "p" {
            output.append("\n")
        }
    }
}
