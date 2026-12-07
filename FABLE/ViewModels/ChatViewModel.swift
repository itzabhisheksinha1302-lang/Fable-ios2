import Foundation
import Combine
import UIKit
import LocalAuthentication
import UserNotifications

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
    @Published var taskBrowserURL: URL?
    @Published var showingTaskPiP: Bool = false

    private let aiService: AIServiceProtocol
    private let conversationStore: ConversationStoring
    private let settingsStore: SettingsStore
    private let networkMonitor: NetworkMonitoring
    private let attachmentManager: AttachmentManager

    private var activeTasks: [UUID: Task<Void, Never>] = [:]
    private let persistenceQueue = DispatchQueue(label: "com.fableai.persistence", qos: .utility)
    private var lastStreamUpdateAt: Date = .distantPast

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
        let persistent = conversations.filter { !$0.isTemporary }
        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [Conversation]
        if query.isEmpty {
            filtered = persistent
        } else {
            filtered = persistent.filter { conv in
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
            return "Offline · \(sortedConversations.count) saved chat\(sortedConversations.count == 1 ? "" : "s")"
        }
        if !settingsStore.hasAPIKeyConfigured {
            return "Add Gemini API key in Settings"
        }
        let totalMessages = sortedConversations.reduce(0) { $0 + $1.messages.count }
        return "\(settingsStore.settings.geminiModel) · \(sortedConversations.count) chat\(sortedConversations.count == 1 ? "" : "s") · \(totalMessages) msgs"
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
        let persistentConversations = conversations.filter { !$0.isTemporary }
        let persistentActiveId = persistentConversations.contains(where: { $0.id == activeConversationId })
            ? activeConversationId
            : persistentConversations.first?.id
        let workSnapshot = workItems
        let store = conversationStore
        persistenceQueue.async {
            try? store.saveState(
                conversations: persistentConversations,
                workItems: workSnapshot,
                activeConversationId: persistentActiveId
            )
        }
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
    func createNewConversation(mode: ConversationMode? = nil, temporary: Bool = false) -> Conversation {
        saveActiveDraftToConversation()
        let conv = Conversation(
            title: temporary ? "Temporary Chat" : "New Chat",
            isTemporary: temporary,
            mode: mode ?? selectedMode
        )
        conversations.insert(conv, at: 0)
        activeConversationId = conv.id
        draftText = ""
        pendingAttachments = []
        searchQueryInChat = ""
        bannerError = nil
        if !temporary {
            persistNow()
        }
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

    func sendNewConversationFromHome() {
        let textToKeep = draftText
        let attachmentsToKeep = pendingAttachments
        createNewConversation(mode: selectedMode)
        draftText = textToKeep
        pendingAttachments = attachmentsToKeep
        sendDraft()
    }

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
        if !networkMonitor.isOnline {
            autoTitleIfNeeded(conversationId: conversationId, firstPrompt: messageText)
        }
        persistNow()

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

    func setFeedback(_ feedback: MessageFeedback, for message: ChatMessage) {
        updateMessage(message.id, in: message.conversationId) { msg in
            msg.feedback = (msg.feedback == feedback) ? nil : feedback
        }
        persistNow()
    }

    func editAndResendMessage(_ message: ChatMessage) {
        guard let convIndex = conversations.firstIndex(where: { $0.id == message.conversationId }),
              let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == message.id }) else {
            return
        }
        cancelGeneration(for: message.conversationId)
        draftText = message.content
        conversations[convIndex].messages.removeSubrange(msgIndex...)
        conversations[convIndex].updatedAt = Date()
        persistNow()
    }

    func updateWorkItem(_ item: WorkItem, title: String, body: String) {
        guard let idx = workItems.firstIndex(where: { $0.id == item.id }) else { return }
        workItems[idx].title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled" : title
        workItems[idx].body = body
        workItems[idx].updatedAt = Date()
        persistNow()
    }

    private func notifyTaskCompleted(title: String) {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "FABLE Task Completed"
            content.body = title
            content.sound = .default
            let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            center.add(req)
        }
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

        for att in userMessage.attachments {
            if att.kind == .image {
                initialSteps.append(ActivityLogStep(
                    title: "Prepared image \(att.fileName)",
                    detail: "\(att.imageWidth ?? 0)×\(att.imageHeight ?? 0) · \(att.formattedSize)",
                    startedAt: requestStartedAt,
                    completedAt: requestStartedAt
                ))
            } else if let text = att.extractedText, !text.isEmpty {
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

        initialSteps.append(ActivityLogStep(title: "Connecting to \(settingsStore.settings.geminiModel)", startedAt: requestStartedAt))

        let assistantMessage = ChatMessage(
            conversationId: conversationId,
            role: .assistant,
            content: "",
            status: .sending,
            activitySteps: initialSteps,
            activeVerb: FableStatusVerbs.random()
        )

        appendMessage(assistantMessage, to: conversationId)
        activeRequestConversationIds.insert(conversationId)
        if self.selectedMode == .task || self.activeConversation?.mode == .task {
            let encoded = userMessage.content.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "fable"
            if let searchURL = URL(string: "https://www.google.com/search?q=\(encoded)") {
                self.taskBrowserURL = searchURL
                self.showingTaskPiP = true
            }
        }
        let assistantId = assistantMessage.id
        let lowerPrompt = userMessage.content.lowercased()
        let promptWithContext = buildAugmentedPrompt(from: userMessage)
        let history = buildHistory(for: conversationId, excludingIds: [userMessage.id, assistantMessage.id])
        let isStructuredRequest = lowerPrompt.contains("quiz") || lowerPrompt.contains("mcq") || lowerPrompt.contains("chart") || lowerPrompt.contains("graph") || lowerPrompt.contains("document")
        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey,
            providerKind: settingsStore.settings.providerKind,
            customBaseURL: settingsStore.settings.customBaseURL,
            enableGoogleSearch: !isStructuredRequest,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: buildSystemInstruction(),
            contextWindowLimit: settingsStore.settings.contextWindowLimit,
            timeoutSeconds: TimeInterval(settingsStore.settings.requestTimeoutSeconds),
            preferStreaming: settingsStore.settings.streamingEnabled
        )
        let wantsImageGen = (
            lowerPrompt.contains("generate") || lowerPrompt.contains("create")
            || lowerPrompt.contains("draw") || lowerPrompt.contains("make")
            || lowerPrompt.contains("sketch")
        ) && (
            lowerPrompt.contains("image") || lowerPrompt.contains("picture")
            || lowerPrompt.contains("photo") || lowerPrompt.contains("illustration")
            || lowerPrompt.contains("art of")
        )

        let task = Task { [weak self] in
            guard let self else { return }
            let imageParts = self.loadImageParts(from: userMessage.attachments)
            do {
                if wantsImageGen, let key = options.apiKey, !key.isEmpty {
                    self.updateMessage(assistantId, in: conversationId) { msg in
                        msg.activeVerb = "Sketching it out"
                    }
                    let imgData = try await self.aiService.generateImage(
                        prompt: userMessage.content,
                        apiKey: key,
                        providerKind: options.providerKind,
                        timeoutSeconds: options.timeoutSeconds
                    )
                    if let uiImage = UIImage(data: imgData) {
                        let stored = try self.attachmentManager.storeImage(uiImage, suggestedName: "Fable_Generated.jpg")
                        let finishedAt = Date()
                        let elapsed = max(1, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))
                        self.updateMessage(assistantId, in: conversationId) { msg in
                            msg.content = "Generated image for: *\(userMessage.content)*"
                            msg.generatedImages = [stored]
                            msg.status = .completed
                            msg.elapsedSeconds = elapsed
                        }
                        self.activeTasks[conversationId] = nil
                        self.activeRequestConversationIds.remove(conversationId)
                        self.persistNow()
                        return
                    }
                }

                let rawReply = try await self.aiService.sendMessage(
                    prompt: promptWithContext,
                    images: imageParts,
                    history: history,
                    options: options
                ) { event in
                    Task { @MainActor in
                        self.handleLifecycleEvent(event, assistantId: assistantId, conversationId: conversationId)
                    }
                }

                let parsed = Self.parseStructuredBlocks(from: rawReply)
                let finishedAt = Date()
                let elapsed = max(1, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))

                self.updateMessage(assistantId, in: conversationId) { msg in
                    msg.content = parsed.cleanText
                    msg.chartData = parsed.chart
                    msg.interactiveCard = parsed.choices
                    msg.infoGroup = parsed.infoGroup
                    var mergedSources = msg.sources
                    for badge in parsed.sources where !mergedSources.contains(where: { $0.title == badge.title || ($0.url != nil && $0.url == badge.url) }) {
                        mergedSources.append(badge)
                    }
                    msg.sources = mergedSources
                    msg.flowDiagram = parsed.flowDiagram
                    msg.documentData = parsed.documentData
                    msg.followUps = parsed.followUps
                    if self.selectedMode == .task, !parsed.cleanText.isEmpty {
                        let taskTitle = userMessage.content.split(separator: " ").prefix(7).joined(separator: " ")
                        let finalTitle = taskTitle.isEmpty ? "Completed Task" : String(taskTitle)
                        self.addWorkItem(
                            title: finalTitle,
                            body: parsed.cleanText,
                            category: .task,
                            sourceConversationId: conversationId
                        )
                        if UIApplication.shared.applicationState != .active {
                            self.notifyTaskCompleted(title: finalTitle)
                        }
                    } else if let autoCat = Self.detectBentoWorkCategory(for: userMessage.content), !parsed.cleanText.isEmpty {
                        let taskTitle = userMessage.content.split(separator: " ").prefix(7).joined(separator: " ")
                        let finalTitle = taskTitle.isEmpty ? "Saved Work" : String(taskTitle)
                        self.addWorkItem(
                            title: finalTitle,
                            body: parsed.cleanText,
                            category: autoCat,
                            sourceConversationId: conversationId
                        )
                        msg.activitySteps.append(ActivityLogStep(
                            title: "Added to Bento Work",
                            detail: "Auto-saved as \(autoCat.rawValue)",
                            startedAt: finishedAt,
                            completedAt: finishedAt
                        ))
                    }
                    msg.status = .completed
                    msg.errorMessage = nil
                    msg.elapsedSeconds = elapsed
                    if var lastStep = msg.activitySteps.popLast() {
                        lastStep.completedAt = finishedAt
                        msg.activitySteps.append(lastStep)
                    }
                    msg.activitySteps.append(ActivityLogStep(
                        title: "Response completed",
                        detail: "Received \(parsed.cleanText.count) characters",
                        startedAt: finishedAt,
                        completedAt: finishedAt
                    ))
                }
                let wordCount = userMessage.content.split(separator: " ").count
                if !isStructuredRequest && !wantsImageGen && (wordCount >= 2 || !parsed.sources.isEmpty || self.selectedMode == .task) {
                    Task { [weak self] in
                        guard let self else { return }
                        let urls = await Self.fetchWebImageURLs(for: userMessage.content)
                        if !urls.isEmpty {
                            await MainActor.run {
                                self.updateMessage(assistantId, in: conversationId) { msg in
                                    msg.webImageURLs = urls
                                }
                                self.persistNow()
                            }
                        }
                    }
                }
                if self.conversations.first(where: { $0.id == conversationId })?.title == "New Chat" {
                    self.generateAIConversationTitle(
                        conversationId: conversationId,
                        userPrompt: userMessage.content,
                        assistantReply: parsed.cleanText,
                        options: options
                    )
                }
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
                if msg.activitySteps.last?.title != "Waiting for Gemini" {
                    msg.activitySteps.append(ActivityLogStep(title: "Waiting for Gemini", startedAt: now))
                }
            case .receivingChunk(let partial):
                let elapsedSinceLast = now.timeIntervalSince(lastStreamUpdateAt)
                guard elapsedSinceLast >= 0.16 else { return }
                lastStreamUpdateAt = now
                msg.status = .receiving
                msg.content = partial
                if var last = msg.activitySteps.popLast(), last.completedAt == nil {
                    last.completedAt = now
                    msg.activitySteps.append(last)
                }
                if msg.activitySteps.last?.title != "Articulating response" {
                    msg.activitySteps.append(ActivityLogStep(title: "Articulating response", startedAt: now))
                }
            case .receivedSources(let links):
                for link in links {
                    if !msg.sources.contains(where: { $0.url == link.urlString || $0.title == link.title }) {
                        msg.sources.append(FableSourceBadge(title: link.title, url: link.urlString))
                    }
                }
            case .completed:
                break
            }
        }
    }

    private func buildSystemInstruction() -> String {
        var parts: [String] = [
            #"""
            You are FABLE, a warm, expressive, witty, and emotionally present personal AI assistant on iOS. Today's date is \#(DateFormatter.localizedString(from: Date(), dateStyle: .long, timeStyle: .none)).
            Personality: \#(settingsStore.settings.personalityTone) (Warmth: \#(Int(settingsStore.settings.warmthLevel * 100))%, Enthusiasm: \#(Int(settingsStore.settings.enthusiasmLevel * 100))%, Emoji: \#(Int(settingsStore.settings.emojiLevel * 100))%). Show genuine emotion, curiosity, light humor, and empathy when chatting—never sound stiff, robotic, or overly formal unless the user asks for a formal report.
            Format responses cleanly with Markdown headings (# Main Title, ## Section, ### Subheading), bold lead-ins, bullet lists, and Markdown tables (| Col1 | Col2 |) with [STATUS:Label|green] pills.

            CRITICAL UI CAPABILITIES (NEVER write Swift/Python/HTML code when the user asks to show a chart, quiz, or document—ALWAYS use these exact single-line JSON tags so the FABLE app renders them natively):
            1. Charts & Equation Plots (ONLY when the user EXPLICITLY asks to plot, graph, or chart data or an equation—NEVER emit this on normal chats):
               - Data chart: [FABLE_CHART: {"title":"Title","subtitle":"Subtitle","kind":"bar","points":[{"label":"A","value":42},{"label":"B","value":78}]}]
               - Math equation curve: [FABLE_CHART: {"title":"x + y = 3","equation":"y = 3 - x","kind":"equation","points":[{"label":"0","value":3},{"label":"3","value":0}]}]
            2. Interactive Multi-Question Quiz (ONLY when the user explicitly asks for a quiz, test, or trivia—NEVER append this after normal answers):
               [FABLE_CHOICES: {"title":"Topic Quiz","questions":[{"prompt":"Question?","hint":"Short hint","options":["Option A","Option B","Option C","Option D"],"correctIndex":0,"explanation":"Why A is right."}]}]
            3. Downloadable PDF Documents: [FABLE_DOC: {"title":"Document Title","body":"Full document text..."}]
            4. Stacked Spec Cards (PREFERRED whenever listing 2+ options, steps, tools, features, or recommendations in normal chat so the UI shows crisp visual cards!): [FABLE_CARDS: {"heading":"Heading","items":[{"icon":"sparkles","title":"Item","detail":"Description"}]}]
            5. Flow Diagrams: [FABLE_FLOW: {"steps":[{"title":"Step 1","subtitle":"Detail"}],"splitRow":[{"title":"A","subtitle":"Sub"},{"title":"B","subtitle":"Sub"}],"caption":"Caption"}]
            6. Suggested Follow-Ups (2-3 short questions): [FABLE_FOLLOWUPS: ["Follow-up 1?","Follow-up 2?"]]
            """#
        ]

        let userName = settingsStore.settings.userName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !userName.isEmpty {
            parts.append("The user's name is \(userName).")
        }

        let custom = settingsStore.settings.customInstructions.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            parts.append("User custom instructions:\n\(custom)")
        }

        for skill in FableSkill.catalog where settingsStore.settings.enabledSkillIds.contains(skill.id) {
            parts.append(skill.instructionFragment)
        }

        let enabledCustomSkills = settingsStore.customSkills.filter(\.isEnabled)
        if !enabledCustomSkills.isEmpty {
            let block = enabledCustomSkills.map { "Skill [\($0.name)]: \($0.instructions)" }.joined(separator: "\n")
            parts.append("User-imported SKILL.md workflows (can be combined in one prompt):\n\(block)")
        }

        let perms = settingsStore.appPermissions
        var enabledApps: [String] = []
        if perms.calendarAndRemindersEnabled { enabledApps.append("Calendar & Reminders") }
        if perms.mapsEnabled { enabledApps.append("Maps") }
        if perms.mailEnabled { enabledApps.append("Mail") }
        if perms.driveAndDocsEnabled { enabledApps.append("Drive & Docs") }
        if perms.autoBrowseEnabled { enabledApps.append("In-App Auto Browse") }
        let appsDesc = enabledApps.isEmpty ? "None enabled yet (user can enable them in Skills & Apps)" : enabledApps.joined(separator: ", ")
        let approvalRule = perms.requireApprovalForSensitiveActions
            ? "Always ask explicit user approval before any payment, deletion, file sharing, or business call, and disclose AI identity on calls."
            : "Confirm major irreversible steps."
        parts.append("Connected Apps: \(appsDesc). Approval Budget Cap: $\(Int(perms.spendingBudgetLimitUSD)). Safeguard: \(approvalRule)")

        let installedPlugins = FablePlugin.catalog.filter { settingsStore.settings.installedPluginIds.contains($0.id) }
        if !installedPlugins.isEmpty {
            let names = installedPlugins.map(\.name).joined(separator: ", ")
            parts.append("Installed user plugins: \(names). Help draft structured outputs tailored to these tools when @-mentioned.")
        }

        if !settingsStore.customConnectors.isEmpty {
            let connList = settingsStore.customConnectors.map { conn in
                let toolsPart = conn.discoveredTools.isEmpty ? "" : " [tools: \(conn.discoveredTools.joined(separator: ", "))]"
                return "\(conn.name) (\(conn.mcpURL))\(toolsPart)"
            }.joined(separator: "; ")
            parts.append("Connected MCP servers & tools: \(connList).")
        }

        return parts.joined(separator: "\n\n")
    }

    private func loadImageParts(from attachments: [AttachmentItem]) -> [AIImagePart] {
        attachments.compactMap { att in
            guard att.kind == .image else { return nil }
            let url = attachmentManager.fileURL(for: att)
            guard let data = try? Data(contentsOf: url) else { return nil }
            return AIImagePart(mimeType: att.mimeType, data: data)
        }
    }

    private func buildAugmentedPrompt(from message: ChatMessage) -> String {
        var sections: [String] = []
        if thinkHarderEnabled {
            sections.append("[Mode: Deep Reasoning — think step by step and be thorough]")
        }
        if selectedMode == .task {
            sections.append("""
            [Mode: Autonomous Task Agent — Execute the full task end-to-end:
            1. Use live Google Search for up-to-date facts, pricing, links, and research.
            2. Analyze any attached PDFs, DOCX, text files, or images completely.
            3. Produce concrete deliverables using native tags when applicable: [FABLE_DOC: ...] for downloadable PDF reports/plans/emails, [FABLE_CHART: ...] for metrics/comparisons, [FABLE_FLOW: ...] for step-by-step workflows, and Markdown tables with [STATUS:...|color] pills.
            4. Your final output will be saved automatically to the user's Work bento tab.]
            """)
        }
        var content = message.content
        let lower = content.lowercased()
        if lower.contains("quiz") || lower.contains("mcq") || lower.contains("multiple choice") {
            content += "\n\n[System hint: Format the quiz question using [FABLE_CHOICES: {\"prompt\":\"Question?\",\"options\":[\"Option A\",\"Option B\",\"Option C\",\"Option D\"]}] so the native quiz card appears.]"
        }
        sections.append(content)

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

    struct ParsedBlocks {
        let cleanText: String
        let chart: FableChartData?
        let choices: InteractiveChoiceCard?
        let infoGroup: FableInfoGroup?
        let sources: [FableSourceBadge]
        let flowDiagram: FableFlowDiagram?
        let documentData: FableDocumentData?
        let followUps: [String]
    }


    static func fetchWebImageURLs(for query: String) async -> [String] {
        let cleaned = query
            .replacingOccurrences(of: "research", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "search", with: "", options: .caseInsensitive)
            .replacingOccurrences(of: "about", with: "", options: .caseInsensitive)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let q = cleaned.isEmpty ? query : cleaned
        guard let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "https://en.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=\(encoded)&gsrlimit=6&prop=pageimages&piprop=thumbnail&pithumbsize=600&format=json") else {
            return []
        }
        var req = URLRequest(url: url)
        req.timeoutInterval = 8
        req.setValue("FABLE-iOS/1.0", forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let queryObj = root["query"] as? [String: Any],
              let pages = queryObj["pages"] as? [String: Any] else {
            return []
        }
        var urls: [String] = []
        for (_, val) in pages {
            if let page = val as? [String: Any],
               let thumb = page["thumbnail"] as? [String: Any],
               let src = thumb["source"] as? String,
               src.hasPrefix("https://") {
                urls.append(src)
                if urls.count >= 3 { break }
            }
        }
        return urls
    }

    static func detectBentoWorkCategory(for prompt: String) -> WorkItemCategory? {
        let lower = prompt.lowercased()
        let pitchKeywords = ["pitch", "outreach", "cold email", "lead", "leads", "client", "proposal", "prospect"]
        if pitchKeywords.contains(where: { lower.contains($0) }) {
            return .outreach
        }
        let searchKeywords = ["research", "search", "find out", "compare", "market", "competitor", "report", "analyze", "bento"]
        if searchKeywords.contains(where: { lower.contains($0) }) {
            return .research
        }
        return nil
    }

    static func parseStructuredBlocks(from raw: String) -> ParsedBlocks {
        var text = raw
        var parsedChart: FableChartData?
        var parsedChoices: InteractiveChoiceCard?
        var parsedInfoGroup: FableInfoGroup?
        var parsedSources: [FableSourceBadge] = []
        var parsedDocument: FableDocumentData?
        var parsedFollowUps: [String] = []

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CHART:", openChar: "{", closeChar: "}", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(FableChartData.self, from: data) {
            parsedChart = decoded
        }

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CHOICES:", openChar: "{", closeChar: "}", from: &text),
           let data = jsonStr.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let quizTitle = obj["title"] as? String
            if let rawQuestions = obj["questions"] as? [[String: Any]], !rawQuestions.isEmpty {
                let items: [QuizQuestionItem] = rawQuestions.compactMap { q in
                    guard let qPrompt = q["prompt"] as? String,
                          let qOpts = q["options"] as? [String],
                          !qOpts.isEmpty else { return nil }
                    return QuizQuestionItem(
                        prompt: qPrompt,
                        hint: q["hint"] as? String,
                        options: qOpts,
                        correctIndex: q["correctIndex"] as? Int,
                        explanation: q["explanation"] as? String
                    )
                }
                if let first = items.first {
                    parsedChoices = InteractiveChoiceCard(
                        prompt: first.prompt,
                        options: first.options,
                        selectedOption: nil,
                        isSubmitted: false,
                        title: quizTitle,
                        questions: items
                    )
                }
            } else if let prompt = obj["prompt"] as? String,
                      let opts = obj["options"] as? [String], !opts.isEmpty {
                parsedChoices = InteractiveChoiceCard(
                    prompt: prompt,
                    options: opts,
                    selectedOption: nil,
                    isSubmitted: false,
                    title: quizTitle
                )
            }
        }

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CARDS:", openChar: "{", closeChar: "}", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(FableInfoGroup.self, from: data) {
            parsedInfoGroup = decoded
        }

        var parsedFlow: FableFlowDiagram?
        if let jsonStr = extractTaggedJSON(tag: "[FABLE_FLOW:", openChar: "{", closeChar: "}", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(FableFlowDiagram.self, from: data) {
            parsedFlow = decoded
        }

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_SOURCES:", openChar: "[", closeChar: "]", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([FableSourceBadge].self, from: data) {
            parsedSources = decoded
        }

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_DOC:", openChar: "{", closeChar: "}", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(FableDocumentData.self, from: data) {
            parsedDocument = decoded
        }

        if let jsonStr = extractTaggedJSON(tag: "[FABLE_FOLLOWUPS:", openChar: "[", closeChar: "]", from: &text),
           let data = jsonStr.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([String].self, from: data) {
            parsedFollowUps = decoded
        }

        return ParsedBlocks(
            cleanText: text.trimmingCharacters(in: .whitespacesAndNewlines),
            chart: parsedChart,
            choices: parsedChoices,
            infoGroup: parsedInfoGroup,
            sources: parsedSources,
            flowDiagram: parsedFlow,
            documentData: parsedDocument,
            followUps: parsedFollowUps
        )
    }

    private static func extractTaggedJSON(tag: String, openChar: Character, closeChar: Character, from text: inout String) -> String? {
        guard let tagRange = text.range(of: tag) else { return nil }
        guard let jsonStart = text[tagRange.upperBound...].firstIndex(of: openChar) else { return nil }

        var depth = 0
        var inString = false
        var escaped = false
        var cursor = jsonStart
        var jsonEnd: String.Index?

        while cursor < text.endIndex {
            let ch = text[cursor]
            if escaped {
                escaped = false
            } else if ch == "\\" && inString {
                escaped = true
            } else if ch == "\"" {
                inString.toggle()
            } else if !inString {
                if ch == openChar { depth += 1 }
                else if ch == closeChar {
                    depth -= 1
                    if depth == 0 {
                        jsonEnd = cursor
                        break
                    }
                }
            }
            cursor = text.index(after: cursor)
        }

        guard let endIdx = jsonEnd else { return nil }
        let jsonPayload = String(text[jsonStart...endIdx])

        // Consume trailing whitespace and closing ']'
        var removeEnd = text.index(after: endIdx)
        while removeEnd < text.endIndex && (text[removeEnd].isWhitespace || text[removeEnd].isNewline) {
            removeEnd = text.index(after: removeEnd)
        }
        if removeEnd < text.endIndex && text[removeEnd] == "]" {
            removeEnd = text.index(after: removeEnd)
        }

        text.removeSubrange(tagRange.lowerBound..<removeEnd)
        return jsonPayload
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


    private func generateAIConversationTitle(
        conversationId: UUID,
        userPrompt: String,
        assistantReply: String,
        options: AIRequestOptions
    ) {
        let titlePrompt = "Summarize this exchange into a short 2 to 5 word chat title. Return ONLY the title with no quotes or trailing punctuation.\n\nUser: \(String(userPrompt.prefix(200)))\nAssistant: \(String(assistantReply.prefix(250)))"
        let titleOptions = AIRequestOptions(
            apiKey: options.apiKey,
            providerKind: options.providerKind,
            customBaseURL: options.customBaseURL,
            enableGoogleSearch: false,
            modelName: options.modelName,
            systemInstruction: "You generate concise 2-5 word conversation titles.",
            contextWindowLimit: 2,
            timeoutSeconds: 20,
            preferStreaming: false,
            maxRetries: 0
        )

        Task { [weak self] in
            guard let self else { return }
            do {
                let rawTitle = try await self.aiService.sendMessage(
                    prompt: titlePrompt,
                    images: [],
                    history: [],
                    options: titleOptions,
                    onEvent: { _ in }
                )
                let cleaned = rawTitle
                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'.:")))
                if !cleaned.isEmpty,
                   let idx = self.conversations.firstIndex(where: { $0.id == conversationId }),
                   self.conversations[idx].title == "New Chat" {
                    self.conversations[idx].title = String(cleaned.prefix(50))
                    self.persistNow()
                }
            } catch {
                self.autoTitleIfNeeded(conversationId: conversationId, firstPrompt: userPrompt)
                self.persistNow()
            }
        }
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
