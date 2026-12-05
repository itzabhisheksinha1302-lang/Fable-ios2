import Foundation
import Combine
import UIKit
import LocalAuthentication

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var conversations: [Conversation] = []
    @Published var activeConversationId: UUID?
    @Published private(set) var workItems: [WorkItem] = []

    @Published var draftText: String = ""
    @Published var pendingAttachments: [AttachmentItem] = []
    @Published var selectedMode: ConversationMode = .chat
    @Published var thinkHarderEnabled: Bool = false
    @Published var searchQueryInChat: String = ""
    @Published var sidebarSearchQuery: String = ""
    @Published var bannerError: String?
    @Published private(set) var activeRequestConversationIds: Set<UUID> = []
    @Published private(set) var unlockedConversationIds: Set<UUID> = []
    @Published private(set) var backendReachable: Bool? = nil

    private let aiService: AIServiceProtocol
    private let conversationStore: ConversationStoring
    private let settingsStore: SettingsStore
    private let networkMonitor: NetworkMonitoring
    private let attachmentManager: AttachmentManager

    private var activeTasks: [UUID: Task<Void, Never>] = [:]
    private var cancellables: Set<AnyCancellable> = []

    init(
        aiService: AIServiceProtocol,
        conversationStore: ConversationStoring,
        settingsStore: SettingsStore,
        networkMonitor: NetworkMonitoring,
        attachmentManager: AttachmentManager
    ) {
        self.aiService = aiService
        self.conversationStore = conversationStore
        self.settingsStore = settingsStore
        self.networkMonitor = networkMonitor
        self.attachmentManager = attachmentManager
        self.thinkHarderEnabled = settingsStore.settings.thinkHarderDefault

        restorePersistedState()
    }

    // MARK: - Computed Properties

    var activeConversation: Conversation? {
        guard let id = activeConversationId else { return nil }
        return conversations.first(where: { $0.id == id })
    }

    var sortedConversations: [Conversation] {
        let filtered: [Conversation]
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if query.isEmpty {
            filtered = conversations
        } else {
            filtered = conversations.filter { conv in
                conv.title.lowercased().contains(query) ||
                conv.messages.contains(where: { $0.content.lowercased().contains(query) })
            }
        }
        return filtered.sorted { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.updatedAt > rhs.updatedAt
        }
    }

    var isCurrentConversationLoading: Bool {
        guard let id = activeConversationId else { return false }
        return activeRequestConversationIds.contains(id)
    }

    var currentConversationMessages: [ChatMessage] {
        guard let conv = activeConversation else { return [] }
        let query = searchQueryInChat.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return conv.messages }
        return conv.messages.filter { $0.content.lowercased().contains(query) }
    }

    var isActiveConversationLockedOut: Bool {
        guard let conv = activeConversation else { return false }
        return conv.isLocked && !unlockedConversationIds.contains(conv.id)
    }

    var greetingText: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let prefix: String
        if hour < 12 { prefix = "Morning" }
        else if hour < 17 { prefix = "Afternoon" }
        else { prefix = "Evening" }

        let name = settingsStore.settings.userName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "\(prefix)!" : "\(prefix), \(name)!"
    }

    var homeStatusSummary: String {
        if !networkMonitor.isOnline {
            return "Offline · \(conversations.count) saved chat\(conversations.count == 1 ? "" : "s")"
        }
        if !settingsStore.isEndpointConfigured {
            return "Local mode · Configure AI endpoint in Settings"
        }
        let totalMessages = conversations.reduce(0) { $0 + $1.messages.count }
        return "\(conversations.count) chat\(conversations.count == 1 ? "" : "s") · \(totalMessages) messages"
    }

    // MARK: - Persistence & Lifecycle

    private func restorePersistedState() {
        let loaded = conversationStore.loadState()
        self.conversations = loaded.conversations
        self.workItems = loaded.workItems
        if let savedActiveId = loaded.activeConversationId,
           loaded.conversations.contains(where: { $0.id == savedActiveId }) {
            self.activeConversationId = savedActiveId
            if let conv = activeConversation {
                self.draftText = conv.draftText
                self.selectedMode = conv.mode
            }
        }
    }

    func persistNow() {
        saveActiveDraftToConversation()
        try? conversationStore.saveState(
            conversations: conversations,
            workItems: workItems,
            activeConversationId: activeConversationId
        )
    }

    func cleanupOrphanedAttachments() {
        var referenced = Set<String>()
        for conv in conversations {
            for msg in conv.messages {
                for att in msg.attachments {
                    referenced.insert(att.storedRelativePath)
                }
            }
        }
        for att in pendingAttachments {
            referenced.insert(att.storedRelativePath)
        }
        for item in workItems {
            if let path = item.attachmentRelativePath {
                referenced.insert(path)
            }
        }
        attachmentManager.cleanupOrphanedFiles(referencedPaths: referenced)
    }

    // MARK: - Conversation Management

    @discardableResult
    func createNewConversation(mode: ConversationMode? = nil) -> Conversation {
        saveActiveDraftToConversation()
        let conv = Conversation(
            title: "New Chat",
            mode: mode ?? selectedMode
        )
        conversations.insert(conv, at: 0)
        activeConversationId = conv.id
        draftText = ""
        pendingAttachments = []
        searchQueryInChat = ""
        bannerError = nil
        persistNow()
        return conv
    }

    func selectConversation(_ id: UUID) {
        guard id != activeConversationId else { return }
        saveActiveDraftToConversation()
        activeConversationId = id
        searchQueryInChat = ""
        bannerError = nil
        if let conv = activeConversation {
            draftText = conv.draftText
            selectedMode = conv.mode
        }
        persistNow()
    }

    func renameActiveConversation(to newTitle: String) {
        let cleaned = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, let index = activeConversationIndex else { return }
        conversations[index].title = String(cleaned.prefix(80))
        conversations[index].updatedAt = Date()
        persistNow()
    }

    func togglePinActiveConversation() {
        guard let index = activeConversationIndex else { return }
        conversations[index].isPinned.toggle()
        conversations[index].updatedAt = Date()
        persistNow()
    }

    func toggleLockActiveConversation() {
        guard let index = activeConversationIndex else { return }
        let convId = conversations[index].id
        conversations[index].isLocked.toggle()
        if conversations[index].isLocked {
            unlockedConversationIds.remove(convId)
        } else {
            unlockedConversationIds.insert(convId)
        }
        persistNow()
    }

    func unlockActiveConversation() {
        guard let conv = activeConversation else { return }
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock '\(conv.title)'") { [weak self] success, _ in
                Task { @MainActor in
                    if success {
                        self?.unlockedConversationIds.insert(conv.id)
                    } else {
                        self?.bannerError = "Authentication cancelled. Conversation remains locked."
                    }
                }
            }
        } else {
            // Fallback for simulators or devices without passcode set
            unlockedConversationIds.insert(conv.id)
        }
    }

    func clearActiveConversationHistory() {
        guard let index = activeConversationIndex else { return }
        let convId = conversations[index].id
        cancelGeneration(for: convId)
        for msg in conversations[index].messages {
            for att in msg.attachments {
                attachmentManager.removeAttachment(att)
            }
        }
        conversations[index].messages = []
        conversations[index].updatedAt = Date()
        persistNow()
    }

    func deleteConversation(_ id: UUID) {
        cancelGeneration(for: id)
        if let index = conversations.firstIndex(where: { $0.id == id }) {
            let removed = conversations.remove(at: index)
            for msg in removed.messages {
                for att in msg.attachments {
                    attachmentManager.removeAttachment(att)
                }
            }
        }
        if activeConversationId == id {
            activeConversationId = conversations.first?.id
            draftText = activeConversation?.draftText ?? ""
        }
        persistNow()
    }

    func deleteAllData() {
        for id in activeTasks.keys {
            cancelGeneration(for: id)
        }
        conversations = []
        workItems = []
        activeConversationId = nil
        draftText = ""
        pendingAttachments = []
        attachmentManager.removeAllAttachments()
        try? conversationStore.clearAll()
    }

    // MARK: - Attachments

    func attachImage(_ image: UIImage) {
        bannerError = nil
        do {
            let item = try attachmentManager.storeImage(image)
            pendingAttachments.append(item)
        } catch {
            bannerError = error.localizedDescription
        }
    }

    func attachDocuments(from urls: [URL]) {
        bannerError = nil
        for url in urls {
            do {
                let item = try attachmentManager.importDocument(from: url)
                pendingAttachments.append(item)
            } catch {
                bannerError = error.localizedDescription
            }
        }
    }

    func removePendingAttachment(_ item: AttachmentItem) {
        pendingAttachments.removeAll(where: { $0.id == item.id })
        attachmentManager.removeAttachment(item)
    }

    func fileURL(for attachment: AttachmentItem) -> URL {
        attachmentManager.fileURL(for: attachment)
    }

    // MARK: - Sending, Streaming, Retry, Cancellation

    func sendDraft() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !pendingAttachments.isEmpty else { return }

        let conversationId: UUID
        if let existing = activeConversationId, conversations.contains(where: { $0.id == existing }) {
            conversationId = existing
        } else {
            let created = createNewConversation(mode: selectedMode)
            conversationId = created.id
        }

        // Prevent duplicate concurrent submissions in the same conversation
        guard !activeRequestConversationIds.contains(conversationId) else {
            bannerError = AIServiceError.duplicateRequest.localizedDescription
            return
        }

        let attachmentsToSend = pendingAttachments
        let messageText = trimmed.isEmpty ? "Attached \(attachmentsToSend.count) file(s)" : trimmed

        draftText = ""
        pendingAttachments = []
        bannerError = nil

        let userMessage = ChatMessage(
            conversationId: conversationId,
            role: .user,
            content: messageText,
            status: networkMonitor.isOnline ? .completed : .queued,
            attachments: attachmentsToSend
        )

        appendMessage(userMessage, to: conversationId)
        autoTitleIfNeeded(conversationId: conversationId, firstPrompt: messageText)
        persistNow()

        // If offline, preserve the user message as queued without fabricating an AI reply
        guard networkMonitor.isOnline else {
            bannerError = AIServiceError.offline.localizedDescription
            return
        }

        dispatchAIRequest(for: conversationId, triggeredBy: userMessage)
    }

    func retryMessage(_ message: ChatMessage) {
        let convId = message.conversationId
        guard !activeRequestConversationIds.contains(convId) else { return }
        guard networkMonitor.isOnline else {
            bannerError = AIServiceError.offline.localizedDescription
            return
        }
        bannerError = nil

        if message.role == .user {
            updateMessage(message.id, in: convId) { msg in
                msg.status = .completed
                msg.errorMessage = nil
            }
            dispatchAIRequest(for: convId, triggeredBy: message)
        } else if let convIndex = conversations.firstIndex(where: { $0.id == convId }),
                  let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == message.id }) {
            // Find the preceding user message and remove the failed assistant stub before retrying
            let precedingUser = conversations[convIndex].messages[..<msgIndex].last(where: { $0.role == .user })
            conversations[convIndex].messages.remove(at: msgIndex)
            persistNow()
            if let userMsg = precedingUser {
                dispatchAIRequest(for: convId, triggeredBy: userMsg)
            }
        }
    }

    func cancelActiveGeneration() {
        guard let convId = activeConversationId else { return }
        cancelGeneration(for: convId)
    }

    func cancelGeneration(for conversationId: UUID) {
        activeTasks[conversationId]?.cancel()
        activeTasks[conversationId] = nil
        activeRequestConversationIds.remove(conversationId)

        if let convIndex = conversations.firstIndex(where: { $0.id == conversationId }),
           let lastIdx = conversations[convIndex].messages.indices.last,
           conversations[convIndex].messages[lastIdx].role == .assistant,
           conversations[convIndex].messages[lastIdx].status.isInFlight {
            conversations[convIndex].messages[lastIdx].status = .cancelled
            conversations[convIndex].messages[lastIdx].errorMessage = "Generation cancelled."
            persistNow()
        }
    }

    func deleteMessage(_ message: ChatMessage) {
        guard let convIndex = conversations.firstIndex(where: { $0.id == message.conversationId }) else { return }
        for att in message.attachments {
            attachmentManager.removeAttachment(att)
        }
        conversations[convIndex].messages.removeAll(where: { $0.id == message.id })
        conversations[convIndex].updatedAt = Date()
        persistNow()
    }

    func copyMessage(_ message: ChatMessage) {
        UIPasteboard.general.string = message.content
    }

    func submitInteractiveChoice(messageId: UUID, conversationId: UUID, option: String) {
        updateMessage(messageId, in: conversationId) { msg in
            msg.interactiveCard?.selectedOption = option
            msg.interactiveCard?.isSubmitted = true
        }
        persistNow()
        draftText = option
        sendDraft()
    }

    func verifyBackendHealth() {
        guard let url = settingsStore.resolvedEndpointURL else {
            backendReachable = false
            return
        }
        Task {
            let healthy = await aiService.checkBackendHealth(
                endpointURL: url,
                authToken: settingsStore.backendAuthToken,
                timeoutSeconds: 10
            )
            self.backendReachable = healthy
        }
    }

    // MARK: - Work Items

    func addWorkItem(title: String, body: String, category: WorkItemCategory = .note, sourceConversationId: UUID? = nil) {
        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedTitle.isEmpty || !cleanedBody.isEmpty else { return }
        let item = WorkItem(
            title: cleanedTitle.isEmpty ? "Untitled Note" : cleanedTitle,
            body: cleanedBody,
            category: category,
            sourceConversationId: sourceConversationId
        )
        workItems.insert(item, at: 0)
        persistNow()
    }

    func deleteWorkItem(_ id: UUID) {
        workItems.removeAll(where: { $0.id == id })
        persistNow()
    }

    // MARK: - Internal AI Pipeline

    private func dispatchAIRequest(for conversationId: UUID, triggeredBy userMessage: ChatMessage) {
        let requestStartedAt = Date()
        var initialSteps: [ActivityLogStep] = []

        // Record real document extraction steps for any attached files
        for att in userMessage.attachments {
            if let text = att.extractedText, !text.isEmpty {
                initialSteps.append(ActivityLogStep(
                    title: "Read \(att.fileName)",
                    detail: att.extractionNote ?? "\(text.count) characters extracted",
                    startedAt: requestStartedAt,
                    completedAt: requestStartedAt
                ))
            } else {
                initialSteps.append(ActivityLogStep(
                    title: "Attached \(att.fileName)",
                    detail: att.extractionNote ?? att.formattedSize,
                    startedAt: requestStartedAt,
                    completedAt: requestStartedAt
                ))
            }
        }

        let sendingStep = ActivityLogStep(title: "Sending request to FABLE backend", startedAt: requestStartedAt)
        initialSteps.append(sendingStep)

        let assistantMessage = ChatMessage(
            conversationId: conversationId,
            role: .assistant,
            content: "",
            status: .sending,
            activitySteps: initialSteps
        )

        appendMessage(assistantMessage, to: conversationId)
        activeRequestConversationIds.insert(conversationId)
        persistNow()

        let promptWithContext = buildAugmentedPrompt(from: userMessage)
        let history = buildHistory(for: conversationId, excludingIds: [userMessage.id, assistantMessage.id])
        let options = AIRequestOptions(
            endpointURL: settingsStore.resolvedEndpointURL,
            authToken: settingsStore.backendAuthToken,
            contextWindowLimit: settingsStore.settings.contextWindowLimit,
            timeoutSeconds: TimeInterval(settingsStore.settings.requestTimeoutSeconds),
            preferStreaming: settingsStore.settings.streamingEnabled
        )

        let assistantId = assistantMessage.id
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let finalReply = try await self.aiService.sendMessage(
                    prompt: promptWithContext,
                    history: history,
                    options: options
                ) { event in
                    Task { @MainActor in
                        self.handleLifecycleEvent(event, assistantId: assistantId, conversationId: conversationId)
                    }
                }

                let finishedAt = Date()
                let elapsed = max(1, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))
                self.updateMessage(assistantId, in: conversationId) { msg in
                    msg.content = finalReply
                    msg.status = .completed
                    msg.errorMessage = nil
                    msg.elapsedSeconds = elapsed
                    if var lastStep = msg.activitySteps.popLast() {
                        lastStep.completedAt = finishedAt
                        msg.activitySteps.append(lastStep)
                    }
                    msg.activitySteps.append(ActivityLogStep(
                        title: "Response completed",
                        detail: "Received \(finalReply.count) characters",
                        startedAt: finishedAt,
                        completedAt: finishedAt
                    ))
                }
                self.backendReachable = true
            } catch let error as AIServiceError where error == .cancelled {
                self.updateMessage(assistantId, in: conversationId) { msg in
                    msg.status = .cancelled
                    msg.errorMessage = error.localizedDescription
                }
            } catch {
                let finishedAt = Date()
                let elapsed = max(0, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))
                self.updateMessage(assistantId, in: conversationId) { msg in
                    msg.status = .failed
                    msg.errorMessage = error.localizedDescription
                    msg.elapsedSeconds = elapsed
                    if var lastStep = msg.activitySteps.popLast() {
                        lastStep.completedAt = finishedAt
                        msg.activitySteps.append(lastStep)
                    }
                }
                self.bannerError = error.localizedDescription
            }

            self.activeTasks[conversationId] = nil
            self.activeRequestConversationIds.remove(conversationId)
            self.persistNow()
        }

        activeTasks[conversationId] = task
    }

    private func handleLifecycleEvent(_ event: AILifecycleEvent, assistantId: UUID, conversationId: UUID) {
        let now = Date()
        updateMessage(assistantId, in: conversationId) { msg in
            switch event {
            case .requestStarted:
                msg.status = .sending
            case .waitingForServer:
                msg.status = .waitingForServer
                if var last = msg.activitySteps.popLast(), last.completedAt == nil {
                    last.completedAt = now
                    msg.activitySteps.append(last)
                }
                if msg.activitySteps.last?.title != "Waiting for server response" {
                    msg.activitySteps.append(ActivityLogStep(title: "Waiting for server response", startedAt: now))
                }
            case .receivingChunk(let partial):
                msg.status = .receiving
                msg.content = partial
                if var last = msg.activitySteps.popLast(), last.completedAt == nil {
                    last.completedAt = now
                    msg.activitySteps.append(last)
                }
                if msg.activitySteps.last?.title != "Receiving response" {
                    msg.activitySteps.append(ActivityLogStep(title: "Receiving response", startedAt: now))
                }
            case .completed:
                break
            }
        }
    }

    private func buildAugmentedPrompt(from message: ChatMessage) -> String {
        var sections: [String] = []
        if thinkHarderEnabled {
            sections.append("[Mode: Deep Reasoning]")
        }
        if selectedMode == .task {
            sections.append("[Mode: Task Execution]")
        }
        sections.append(message.content)

        for att in message.attachments {
            if let extracted = att.extractedText, !extracted.isEmpty {
                sections.append("\n--- Attached Document: \(att.fileName) ---\n\(extracted)\n--- End Document ---")
            }
        }
        return sections.joined(separator: "\n")
    }

    private func buildHistory(for conversationId: UUID, excludingIds: Set<UUID>) -> [AIHistoryMessage] {
        guard let conv = conversations.first(where: { $0.id == conversationId }) else { return [] }
        return conv.messages.compactMap { msg in
            guard !excludingIds.contains(msg.id),
                  msg.status == .completed,
                  !msg.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return AIHistoryMessage(role: msg.role.rawValue, content: msg.content)
        }
    }

    private var activeConversationIndex: Int? {
        guard let id = activeConversationId else { return nil }
        return conversations.firstIndex(where: { $0.id == id })
    }

    private func saveActiveDraftToConversation() {
        guard let index = activeConversationIndex else { return }
        conversations[index].draftText = draftText
        conversations[index].mode = selectedMode
    }

    private func appendMessage(_ message: ChatMessage, to conversationId: UUID) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationId }) else { return }
        conversations[index].messages.append(message)
        conversations[index].updatedAt = Date()
    }

    private func updateMessage(_ messageId: UUID, in conversationId: UUID, mutate: (inout ChatMessage) -> Void) {
        guard let convIndex = conversations.firstIndex(where: { $0.id == conversationId }),
              let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == messageId }) else {
            return
        }
        mutate(&conversations[convIndex].messages[msgIndex])
        conversations[convIndex].updatedAt = Date()
    }

    private func autoTitleIfNeeded(conversationId: UUID, firstPrompt: String) {
        guard let index = conversations.firstIndex(where: { $0.id == conversationId }),
              conversations[index].title == "New Chat" else {
            return
        }
        let words = firstPrompt.split(separator: " ").prefix(6).joined(separator: " ")
        let candidate = String(words.prefix(40)).trimmingCharacters(in: .whitespacesAndNewlines)
        if !candidate.isEmpty {
            conversations[index].title = candidate
        }
    }
}
