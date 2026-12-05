import XCTest
@testable import FABLE

final class ConversationStoreTests: XCTestCase {
    private var tempDir: URL!
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        suiteName = "fable.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        try? FileManager.default.removeItem(at: tempDir)
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testSaveAndRestorePreservesOrderIdentifiersAndDraft() throws {
        let store = ConversationStore(baseDirectory: tempDir, legacyDefaults: defaults)
        let convId = UUID()
        let firstMsg = ChatMessage(conversationId: convId, role: .user, content: "First message", status: .completed)
        let secondMsg = ChatMessage(conversationId: convId, role: .assistant, content: "Second reply", status: .completed)
        let conv = Conversation(
            id: convId,
            title: "Project Notes",
            isPinned: true,
            draftText: "Unfinished follow-up",
            messages: [firstMsg, secondMsg]
        )

        try store.saveState(conversations: [conv], workItems: [], activeConversationId: convId)

        let reloaded = store.loadState()
        XCTAssertEqual(reloaded.activeConversationId, convId)
        XCTAssertEqual(reloaded.conversations.count, 1)
        let restored = try XCTUnwrap(reloaded.conversations.first)
        XCTAssertEqual(restored.title, "Project Notes")
        XCTAssertTrue(restored.isPinned)
        XCTAssertEqual(restored.draftText, "Unfinished follow-up")
        XCTAssertEqual(restored.messages.map(\.id), [firstMsg.id, secondMsg.id])
        XCTAssertEqual(restored.messages.map(\.content), ["First message", "Second reply"])
    }

    func testInterruptedInFlightMessagesRecoverToFailedOnRelaunch() throws {
        let store = ConversationStore(baseDirectory: tempDir, legacyDefaults: defaults)
        let convId = UUID()
        let inFlight = ChatMessage(conversationId: convId, role: .assistant, content: "", status: .waitingForServer)
        let conv = Conversation(id: convId, title: "Interrupted", messages: [inFlight])

        try store.saveState(conversations: [conv], workItems: [], activeConversationId: convId)

        let reloaded = store.loadState()
        let restoredMsg = try XCTUnwrap(reloaded.conversations.first?.messages.first)
        XCTAssertEqual(restoredMsg.status, .failed)
        XCTAssertNotNil(restoredMsg.errorMessage)
    }
}
