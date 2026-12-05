import XCTest
@testable import FABLE

final class AttachmentAndDocumentTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        super.tearDown()
    }

    func testPlainTextExtraction() throws {
        let fileURL = tempDir.appendingPathComponent("notes.txt")
        try "FABLE offline test document content.".write(to: fileURL, atomically: true, encoding: .utf8)

        let result = try DocumentExtractor.extract(from: fileURL)
        XCTAssertEqual(result.kind, .text)
        XCTAssertEqual(result.extractedText, "FABLE offline test document content.")
    }

    func testUnsupportedFormatThrowsClearError() throws {
        let fileURL = tempDir.appendingPathComponent("archive.bin")
        try Data([0x00, 0x01, 0x02]).write(to: fileURL)

        XCTAssertThrowsError(try DocumentExtractor.extract(from: fileURL)) { error in
            XCTAssertEqual(error as? DocumentExtractionError, .unsupportedFormat("bin"))
        }
    }

    func testOrphanedAttachmentsAreCleanedUp() throws {
        let manager = AttachmentManager(baseDirectory: tempDir)
        let kept = tempDir.appendingPathComponent("keep.txt")
        let orphan = tempDir.appendingPathComponent("orphan.txt")
        try Data("a".utf8).write(to: kept)
        try Data("b".utf8).write(to: orphan)

        manager.cleanupOrphanedFiles(referencedPaths: ["keep.txt"])

        XCTAssertTrue(FileManager.default.fileExists(atPath: kept.path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: orphan.path))
    }
}
