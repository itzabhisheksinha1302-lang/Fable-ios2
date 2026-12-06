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

    private func dispatchAIRequest(for conversationId: UUID, triggeredBy userMessage: ChatMessage) {\n        let requestStartedAt = Date()\n        var initialSteps: [ActivityLogStep] = []\n\n        for att in userMessage.attachments {\n            if att.kind == .image {\n                initialSteps.append(ActivityLogStep(\n                    title: "Prepared image \(att.fileName)",\n                    detail: "\(att.imageWidth ?? 0)×\(att.imageHeight ?? 0) · \(att.formattedSize)",\n                    startedAt: requestStartedAt,\n                    completedAt: requestStartedAt\n                ))\n            } else if let text = att.extractedText, !text.isEmpty {\n                initialSteps.append(ActivityLogStep(\n                    title: "Read \(att.fileName)",\n                    detail: att.extractionNote ?? "\(text.count) characters extracted",\n                    startedAt: requestStartedAt,\n                    completedAt: requestStartedAt\n                ))\n            } else {\n                initialSteps.append(ActivityLogStep(\n                    title: "Attached \(att.fileName)",\n                    detail: att.extractionNote ?? att.formattedSize,\n                    startedAt: requestStartedAt,\n                    completedAt: requestStartedAt\n                ))\n            }\n        }\n\n        initialSteps.append(ActivityLogStep(title: "Connecting to \(settingsStore.settings.geminiModel)", startedAt: requestStartedAt))\n\n        let assistantMessage = ChatMessage(\n            conversationId: conversationId,\n            role: .assistant,\n            content: "",\n            status: .sending,\n            activitySteps: initialSteps,\n            activeVerb: FableStatusVerbs.random()\n        )\n\n        appendMessage(assistantMessage, to: conversationId)\n        activeRequestConversationIds.insert(conversationId)\n        if self.selectedMode == .task || self.activeConversation?.mode == .task {\n            let encoded = userMessage.content.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "fable"\n            if let searchURL = URL(string: "https://www.google.com/search?q=\(encoded)") {\n                self.taskBrowserURL = searchURL\n                self.showingTaskPiP = true\n            }\n        }\n        let assistantId = assistantMessage.id\n        let lowerPrompt = userMessage.content.lowercased()\n        let promptWithContext = buildAugmentedPrompt(from: userMessage)\n        let history = buildHistory(for: conversationId, excludingIds: [userMessage.id, assistantMessage.id])\n        let isStructuredRequest = lowerPrompt.contains("quiz") || lowerPrompt.contains("mcq") || lowerPrompt.contains("chart") || lowerPrompt.contains("graph") || lowerPrompt.contains("document")\n        let options = AIRequestOptions(\n            apiKey: settingsStore.geminiAPIKey,\n            providerKind: settingsStore.settings.providerKind,\n            customBaseURL: settingsStore.settings.customBaseURL,\n            enableGoogleSearch: !isStructuredRequest,\n            modelName: settingsStore.settings.geminiModel,\n            systemInstruction: buildSystemInstruction(),\n            contextWindowLimit: settingsStore.settings.contextWindowLimit,\n            timeoutSeconds: TimeInterval(settingsStore.settings.requestTimeoutSeconds),\n            preferStreaming: settingsStore.settings.streamingEnabled\n        )\n        let wantsImageGen = (\n            lowerPrompt.contains("generate") || lowerPrompt.contains("create")\n            || lowerPrompt.contains("draw") || lowerPrompt.contains("make")\n            || lowerPrompt.contains("sketch")\n        ) && (\n            lowerPrompt.contains("image") || lowerPrompt.contains("picture")\n            || lowerPrompt.contains("photo") || lowerPrompt.contains("illustration")\n            || lowerPrompt.contains("art of")\n        )\n\n        let task = Task { [weak self] in\n            guard let self else { return }\n            let imageParts = self.loadImageParts(from: userMessage.attachments)\n            do {\n                if wantsImageGen, let key = options.apiKey, !key.isEmpty {\n                    self.updateMessage(assistantId, in: conversationId) { msg in\n                        msg.activeVerb = "Sketching it out"\n                    }\n                    let imgData = try await self.aiService.generateImage(\n                        prompt: userMessage.content,\n                        apiKey: key,\n                        providerKind: options.providerKind,\n                        timeoutSeconds: options.timeoutSeconds\n                    )\n                    if let uiImage = UIImage(data: imgData) {\n                        let stored = try self.attachmentManager.storeImage(uiImage, suggestedName: "Fable_Generated.jpg")\n                        let finishedAt = Date()\n                        let elapsed = max(1, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))\n                        self.updateMessage(assistantId, in: conversationId) { msg in\n                            msg.content = "Generated image for: *\(userMessage.content)*"\n                            msg.generatedImages = [stored]\n                            msg.status = .completed\n                            msg.elapsedSeconds = elapsed\n                        }\n                        self.activeTasks[conversationId] = nil\n                        self.activeRequestConversationIds.remove(conversationId)\n                        self.persistNow()\n                        return\n                    }\n                }\n\n                let rawReply = try await self.aiService.sendMessage(\n                    prompt: promptWithContext,\n                    images: imageParts,\n                    history: history,\n                    options: options\n                ) { event in\n                    Task { @MainActor in\n                        self.handleLifecycleEvent(event, assistantId: assistantId, conversationId: conversationId)\n                    }\n                }\n\n                let parsed = Self.parseStructuredBlocks(from: rawReply)\n                let finishedAt = Date()\n                let elapsed = max(1, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))\n\n                self.updateMessage(assistantId, in: conversationId) { msg in\n                    msg.content = parsed.cleanText\n                    msg.chartData = parsed.chart\n                    msg.interactiveCard = parsed.choices\n                    msg.infoGroup = parsed.infoGroup\n                    var mergedSources = msg.sources\n                    for badge in parsed.sources where !mergedSources.contains(where: { $0.title == badge.title || ($0.url != nil && $0.url == badge.url) }) {\n                        mergedSources.append(badge)\n                    }\n                    msg.sources = mergedSources\n                    msg.flowDiagram = parsed.flowDiagram\n                    msg.documentData = parsed.documentData\n                    msg.followUps = parsed.followUps\n                    if self.selectedMode == .task, !parsed.cleanText.isEmpty {\n                        let taskTitle = userMessage.content.split(separator: " ").prefix(7).joined(separator: " ")\n                        let finalTitle = taskTitle.isEmpty ? "Completed Task" : String(taskTitle)\n                        self.addWorkItem(\n                            title: finalTitle,\n                            body: parsed.cleanText,\n                            category: .task,\n                            sourceConversationId: conversationId\n                        )\n                        if UIApplication.shared.applicationState != .active {\n                            self.notifyTaskCompleted(title: finalTitle)\n                        }\n                    } else if let autoCat = Self.detectBentoWorkCategory(for: userMessage.content), !parsed.cleanText.isEmpty {\n                        let taskTitle = userMessage.content.split(separator: " ").prefix(7).joined(separator: " ")\n                        let finalTitle = taskTitle.isEmpty ? "Saved Work" : String(taskTitle)\n                        self.addWorkItem(\n                            title: finalTitle,\n                            body: parsed.cleanText,\n                            category: autoCat,\n                            sourceConversationId: conversationId\n                        )\n                        msg.activitySteps.append(ActivityLogStep(\n                            title: "Added to Bento Work",\n                            detail: "Auto-saved as \(autoCat.rawValue)",\n                            startedAt: finishedAt,\n                            completedAt: finishedAt\n                        ))\n                    }\n                    msg.status = .completed\n                    msg.errorMessage = nil\n                    msg.elapsedSeconds = elapsed\n                    if var lastStep = msg.activitySteps.popLast() {\n                        lastStep.completedAt = finishedAt\n                        msg.activitySteps.append(lastStep)\n                    }\n                    msg.activitySteps.append(ActivityLogStep(\n                        title: "Response completed",\n                        detail: "Received \(parsed.cleanText.count) characters",\n                        startedAt: finishedAt,\n                        completedAt: finishedAt\n                    ))\n                }\n                let wordCount = userMessage.content.split(separator: " ").count\n                if !isStructuredRequest && !wantsImageGen && (wordCount >= 2 || !parsed.sources.isEmpty || self.selectedMode == .task) {\n                    Task { [weak self] in\n                        guard let self else { return }\n                        let urls = await Self.fetchWebImageURLs(for: userMessage.content)\n                        if !urls.isEmpty {\n                            await MainActor.run {\n                                self.updateMessage(assistantId, in: conversationId) { msg in\n                                    msg.webImageURLs = urls\n                                }\n                                self.persistNow()\n                            }\n                        }\n                    }\n                }\n                if self.conversations.first(where: { $0.id == conversationId })?.title == "New Chat" {\n                    self.generateAIConversationTitle(\n                        conversationId: conversationId,\n                        userPrompt: userMessage.content,\n                        assistantReply: parsed.cleanText,\n                        options: options\n                    )\n                }\n            } catch let error as AIServiceError where error == .cancelled {\n                self.updateMessage(assistantId, in: conversationId) { msg in\n                    msg.status = .cancelled\n                    msg.errorMessage = error.localizedDescription\n                }\n            } catch {\n                let finishedAt = Date()\n                let elapsed = max(0, Int(finishedAt.timeIntervalSince(requestStartedAt).rounded()))\n                self.updateMessage(assistantId, in: conversationId) { msg in\n                    msg.status = .failed\n                    msg.errorMessage = error.localizedDescription\n                    msg.elapsedSeconds = elapsed\n                    if var lastStep = msg.activitySteps.popLast() {\n                        lastStep.completedAt = finishedAt\n                        msg.activitySteps.append(lastStep)\n                    }\n                }\n                self.bannerError = error.localizedDescription\n            }\n\n            self.activeTasks[conversationId] = nil\n            self.activeRequestConversationIds.remove(conversationId)\n            self.persistNow()\n        }\n\n        activeTasks[conversationId] = task\n    }\n\n    private func handleLifecycleEvent(_ event: AILifecycleEvent, assistantId: UUID, conversationId: UUID) {\n        let now = Date()\n        updateMessage(assistantId, in: conversationId) { msg in\n            switch event {\n            case .requestStarted:\n                msg.status = .sending\n            case .waitingForServer:\n                msg.status = .waitingForServer\n                if var last = msg.activitySteps.popLast(), last.completedAt == nil {\n                    last.completedAt = now\n                    msg.activitySteps.append(last)\n                }\n                if msg.activitySteps.last?.title != "Waiting for Gemini" {\n                    msg.activitySteps.append(ActivityLogStep(title: "Waiting for Gemini", startedAt: now))\n                }\n            case .receivingChunk(let partial):\n                let elapsedSinceLast = now.timeIntervalSince(lastStreamUpdateAt)\n                guard elapsedSinceLast >= 0.16 else { return }\n                lastStreamUpdateAt = now\n                msg.status = .receiving\n                msg.content = partial\n                if var last = msg.activitySteps.popLast(), last.completedAt == nil {\n                    last.completedAt = now\n                    msg.activitySteps.append(last)\n                }\n                if msg.activitySteps.last?.title != "Articulating response" {\n                    msg.activitySteps.append(ActivityLogStep(title: "Articulating response", startedAt: now))\n                }\n            case .receivedSources(let links):\n                for link in links {\n                    if !msg.sources.contains(where: { $0.url == link.urlString || $0.title == link.title }) {\n                        msg.sources.append(FableSourceBadge(title: link.title, url: link.urlString))\n                    }\n                }\n            case .completed:\n                break\n            }\n        }\n    }\n\n    private func buildSystemInstruction() -> String {\n        var parts: [String] = [\n            #"""\n            You are FABLE, a warm, expressive, witty, and emotionally present personal AI assistant on iOS. Today's date is \#(DateFormatter.localizedString(from: Date(), dateStyle: .long, timeStyle: .none)).\n            Personality: \#(settingsStore.settings.personalityTone) (Warmth: \#(Int(settingsStore.settings.warmthLevel * 100))%, Enthusiasm: \#(Int(settingsStore.settings.enthusiasmLevel * 100))%, Emoji: \#(Int(settingsStore.settings.emojiLevel * 100))%). Show genuine emotion, curiosity, light humor, and empathy when chatting—never sound stiff, robotic, or overly formal unless the user asks for a formal report.\n            Format responses cleanly with Markdown headings (# Main Title, ## Section, ### Subheading), bold lead-ins, bullet lists, and Markdown tables (| Col1 | Col2 |) with [STATUS:Label|green] pills.\n\n            CRITICAL UI CAPABILITIES (NEVER write Swift/Python/HTML code when the user asks to show a chart, quiz, or document—ALWAYS use these exact single-line JSON tags so the FABLE app renders them natively):\n            1. Charts & Equation Plots (ONLY when the user EXPLICITLY asks to plot, graph, or chart data or an equation—NEVER emit this on normal chats):\n               - Data chart: [FABLE_CHART: {"title":"Title","subtitle":"Subtitle","kind":"bar","points":[{"label":"A","value":42},{"label":"B","value":78}]}]\n               - Math equation curve: [FABLE_CHART: {"title":"x + y = 3","equation":"y = 3 - x","kind":"equation","points":[{"label":"0","value":3},{"label":"3","value":0}]}]\n            2. Interactive Multi-Question Quiz (ONLY when the user explicitly asks for a quiz, test, or trivia—NEVER append this after normal answers):\n               [FABLE_CHOICES: {"title":"Topic Quiz","questions":[{"prompt":"Question?","hint":"Short hint","options":["Option A","Option B","Option C","Option D"],"correctIndex":0,"explanation":"Why A is right."}]}]\n            3. Downloadable PDF Documents: [FABLE_DOC: {"title":"Document Title","body":"Full document text..."}]\n            4. Stacked Spec Cards: [FABLE_CARDS: {"heading":"Heading","items":[{"icon":"sparkles","title":"Item","detail":"Description"}]}]\n            5. Flow Diagrams: [FABLE_FLOW: {"steps":[{"title":"Step 1","subtitle":"Detail"}],"splitRow":[{"title":"A","subtitle":"Sub"},{"title":"B","subtitle":"Sub"}],"caption":"Caption"}]\n            6. Suggested Follow-Ups (2-3 short questions): [FABLE_FOLLOWUPS: ["Follow-up 1?","Follow-up 2?"]]\n            """#\n        ]\n\n        let userName = settingsStore.settings.userName.trimmingCharacters(in: .whitespacesAndNewlines)\n        if !userName.isEmpty {\n            parts.append("The user's name is \(userName).")\n        }\n\n        let custom = settingsStore.settings.customInstructions.trimmingCharacters(in: .whitespacesAndNewlines)\n        if !custom.isEmpty {\n            parts.append("User custom instructions:\n\(custom)")\n        }\n\n        for skill in FableSkill.catalog where settingsStore.settings.enabledSkillIds.contains(skill.id) {\n            parts.append(skill.instructionFragment)\n        }\n\n        let installedPlugins = FablePlugin.catalog.filter { settingsStore.settings.installedPluginIds.contains($0.id) }\n        if !installedPlugins.isEmpty {\n            let names = installedPlugins.map(\.name).joined(separator: ", ")\n            parts.append("Installed user plugins: \(names). Help draft structured outputs tailored to these tools when @-mentioned.")\n        }\n\n        if !settingsStore.customConnectors.isEmpty {\n            let connList = settingsStore.customConnectors.map { "\($0.name) (\($0.mcpURL))" }.joined(separator: ", ")\n            parts.append("Configured MCP connectors: \(connList).")\n        }\n\n        return parts.joined(separator: "\n\n")\n    }\n\n    private func loadImageParts(from attachments: [AttachmentItem]) -> [AIImagePart] {\n        attachments.compactMap { att in\n            guard att.kind == .image else { return nil }\n            let url = attachmentManager.fileURL(for: att)\n            guard let data = try? Data(contentsOf: url) else { return nil }\n            return AIImagePart(mimeType: att.mimeType, data: data)\n        }\n    }\n\n    private func buildAugmentedPrompt(from message: ChatMessage) -> String {\n        var sections: [String] = []\n        if thinkHarderEnabled {\n            sections.append("[Mode: Deep Reasoning — think step by step and be thorough]")\n        }\n        if selectedMode == .task {\n            sections.append("""\n            [Mode: Autonomous Task Agent — Execute the full task end-to-end:\n            1. Use live Google Search for up-to-date facts, pricing, links, and research.\n            2. Analyze any attached PDFs, DOCX, text files, or images completely.\n            3. Produce concrete deliverables using native tags when applicable: [FABLE_DOC: ...] for downloadable PDF reports/plans/emails, [FABLE_CHART: ...] for metrics/comparisons, [FABLE_FLOW: ...] for step-by-step workflows, and Markdown tables with [STATUS:...|color] pills.\n            4. Your final output will be saved automatically to the user's Work bento tab.]\n            """)\n        }\n        var content = message.content\n        let lower = content.lowercased()\n        if lower.contains("quiz") || lower.contains("mcq") || lower.contains("multiple choice") {\n            content += "\n\n[System hint: Format the quiz question using [FABLE_CHOICES: {\"prompt\":\"Question?\",\"options\":[\"Option A\",\"Option B\",\"Option C\",\"Option D\"]}] so the native quiz card appears.]"\n        }\n        sections.append(content)\n\n        for att in message.attachments {\n            if let extracted = att.extractedText, !extracted.isEmpty {\n                sections.append("\n--- Attached Document: \(att.fileName) ---\n\(extracted)\n--- End Document ---")\n            }\n        }\n        return sections.joined(separator: "\n")\n    }\n\n    private func buildHistory(for conversationId: UUID, excludingIds: Set<UUID>) -> [AIHistoryMessage] {\n        guard let conv = conversations.first(where: { $0.id == conversationId }) else { return [] }\n        return conv.messages.compactMap { msg in\n            guard !excludingIds.contains(msg.id),\n                  msg.status == .completed,\n                  !msg.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {\n                return nil\n            }\n            return AIHistoryMessage(role: msg.role.rawValue, content: msg.content)\n        }\n    }\n\n    struct ParsedBlocks {\n        let cleanText: String\n        let chart: FableChartData?\n        let choices: InteractiveChoiceCard?\n        let infoGroup: FableInfoGroup?\n        let sources: [FableSourceBadge]\n        let flowDiagram: FableFlowDiagram?\n        let documentData: FableDocumentData?\n        let followUps: [String]\n    }\n\n\n    static func fetchWebImageURLs(for query: String) async -> [String] {\n        let cleaned = query\n            .replacingOccurrences(of: "research", with: "", options: .caseInsensitive)\n            .replacingOccurrences(of: "search", with: "", options: .caseInsensitive)\n            .replacingOccurrences(of: "about", with: "", options: .caseInsensitive)\n            .trimmingCharacters(in: .whitespacesAndNewlines)\n        let q = cleaned.isEmpty ? query : cleaned\n        guard let encoded = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),\n              let url = URL(string: "https://en.wikipedia.org/w/api.php?action=query&generator=search&gsrsearch=\(encoded)&gsrlimit=6&prop=pageimages&piprop=thumbnail&pithumbsize=600&format=json") else {\n            return []\n        }\n        var req = URLRequest(url: url)\n        req.timeoutInterval = 8\n        req.setValue("FABLE-iOS/1.0", forHTTPHeaderField: "User-Agent")\n        guard let (data, resp) = try? await URLSession.shared.data(for: req),\n              let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode),\n              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],\n              let queryObj = root["query"] as? [String: Any],\n              let pages = queryObj["pages"] as? [String: Any] else {\n            return []\n        }\n        var urls: [String] = []\n        for (_, val) in pages {\n            if let page = val as? [String: Any],\n               let thumb = page["thumbnail"] as? [String: Any],\n               let src = thumb["source"] as? String,\n               src.hasPrefix("https://") {\n                urls.append(src)\n                if urls.count >= 3 { break }\n            }\n        }\n        return urls\n    }\n\n    static func detectBentoWorkCategory(for prompt: String) -> WorkItemCategory? {\n        let lower = prompt.lowercased()\n        let pitchKeywords = ["pitch", "outreach", "cold email", "lead", "leads", "client", "proposal", "prospect"]\n        if pitchKeywords.contains(where: { lower.contains($0) }) {\n            return .outreach\n        }\n        let searchKeywords = ["research", "search", "find out", "compare", "market", "competitor", "report", "analyze", "bento"]\n        if searchKeywords.contains(where: { lower.contains($0) }) {\n            return .research\n        }\n        return nil\n    }\n\n    static func parseStructuredBlocks(from raw: String) -> ParsedBlocks {\n        var text = raw\n        var parsedChart: FableChartData?\n        var parsedChoices: InteractiveChoiceCard?\n        var parsedInfoGroup: FableInfoGroup?\n        var parsedSources: [FableSourceBadge] = []\n        var parsedDocument: FableDocumentData?\n        var parsedFollowUps: [String] = []\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CHART:", openChar: "{", closeChar: "}", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode(FableChartData.self, from: data) {\n            parsedChart = decoded\n        }\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CHOICES:", openChar: "{", closeChar: "}", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {\n            let quizTitle = obj["title"] as? String\n            if let rawQuestions = obj["questions"] as? [[String: Any]], !rawQuestions.isEmpty {\n                let items: [QuizQuestionItem] = rawQuestions.compactMap { q in\n                    guard let qPrompt = q["prompt"] as? String,\n                          let qOpts = q["options"] as? [String],\n                          !qOpts.isEmpty else { return nil }\n                    return QuizQuestionItem(\n                        prompt: qPrompt,\n                        hint: q["hint"] as? String,\n                        options: qOpts,\n                        correctIndex: q["correctIndex"] as? Int,\n                        explanation: q["explanation"] as? String\n                    )\n                }\n                if let first = items.first {\n                    parsedChoices = InteractiveChoiceCard(\n                        prompt: first.prompt,\n                        options: first.options,\n                        selectedOption: nil,\n                        isSubmitted: false,\n                        title: quizTitle,\n                        questions: items\n                    )\n                }\n            } else if let prompt = obj["prompt"] as? String,\n                      let opts = obj["options"] as? [String], !opts.isEmpty {\n                parsedChoices = InteractiveChoiceCard(\n                    prompt: prompt,\n                    options: opts,\n                    selectedOption: nil,\n                    isSubmitted: false,\n                    title: quizTitle\n                )\n            }\n        }\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_CARDS:", openChar: "{", closeChar: "}", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode(FableInfoGroup.self, from: data) {\n            parsedInfoGroup = decoded\n        }\n\n        var parsedFlow: FableFlowDiagram?\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_FLOW:", openChar: "{", closeChar: "}", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode(FableFlowDiagram.self, from: data) {\n            parsedFlow = decoded\n        }\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_SOURCES:", openChar: "[", closeChar: "]", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode([FableSourceBadge].self, from: data) {\n            parsedSources = decoded\n        }\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_DOC:", openChar: "{", closeChar: "}", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode(FableDocumentData.self, from: data) {\n            parsedDocument = decoded\n        }\n\n        if let jsonStr = extractTaggedJSON(tag: "[FABLE_FOLLOWUPS:", openChar: "[", closeChar: "]", from: &text),\n           let data = jsonStr.data(using: .utf8),\n           let decoded = try? JSONDecoder().decode([String].self, from: data) {\n            parsedFollowUps = decoded\n        }\n\n        return ParsedBlocks(\n            cleanText: text.trimmingCharacters(in: .whitespacesAndNewlines),\n            chart: parsedChart,\n            choices: parsedChoices,\n            infoGroup: parsedInfoGroup,\n            sources: parsedSources,\n            flowDiagram: parsedFlow,\n            documentData: parsedDocument,\n            followUps: parsedFollowUps\n        )\n    }\n\n    private static func extractTaggedJSON(tag: String, openChar: Character, closeChar: Character, from text: inout String) -> String? {\n        guard let tagRange = text.range(of: tag) else { return nil }\n        guard let jsonStart = text[tagRange.upperBound...].firstIndex(of: openChar) else { return nil }\n\n        var depth = 0\n        var inString = false\n        var escaped = false\n        var cursor = jsonStart\n        var jsonEnd: String.Index?\n\n        while cursor < text.endIndex {\n            let ch = text[cursor]\n            if escaped {\n                escaped = false\n            } else if ch == "\\" && inString {\n                escaped = true\n            } else if ch == "\"" {\n                inString.toggle()\n            } else if !inString {\n                if ch == openChar { depth += 1 }\n                else if ch == closeChar {\n                    depth -= 1\n                    if depth == 0 {\n                        jsonEnd = cursor\n                        break\n                    }\n                }\n            }\n            cursor = text.index(after: cursor)\n        }\n\n        guard let endIdx = jsonEnd else { return nil }\n        let jsonPayload = String(text[jsonStart...endIdx])\n\n        // Consume trailing whitespace and closing ']'\n        var removeEnd = text.index(after: endIdx)\n        while removeEnd < text.endIndex && (text[removeEnd].isWhitespace || text[removeEnd].isNewline) {\n            removeEnd = text.index(after: removeEnd)\n        }\n        if removeEnd < text.endIndex && text[removeEnd] == "]" {\n            removeEnd = text.index(after: removeEnd)\n        }\n\n        text.removeSubrange(tagRange.lowerBound..<removeEnd)\n        return jsonPayload\n    }\n\n    private var activeConversationIndex: Int? {\n        guard let id = activeConversationId else { return nil }\n        return conversations.firstIndex(where: { $0.id == id })\n    }\n\n    private func saveActiveDraftToConversation() {\n        guard let index = activeConversationIndex else { return }\n        conversations[index].draftText = draftText\n        conversations[index].mode = selectedMode\n    }\n\n    private func appendMessage(_ message: ChatMessage, to conversationId: UUID) {\n        guard let index = conversations.firstIndex(where: { $0.id == conversationId }) else { return }\n        conversations[index].messages.append(message)\n        conversations[index].updatedAt = Date()\n    }\n\n    private func updateMessage(_ messageId: UUID, in conversationId: UUID, mutate: (inout ChatMessage) -> Void) {\n        guard let convIndex = conversations.firstIndex(where: { $0.id == conversationId }),\n              let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == messageId }) else {\n            return\n        }\n        mutate(&conversations[convIndex].messages[msgIndex])\n        conversations[convIndex].updatedAt = Date()\n    }\n\n\n    private func generateAIConversationTitle(\n        conversationId: UUID,\n        userPrompt: String,\n        assistantReply: String,\n        options: AIRequestOptions\n    ) {\n        let titlePrompt = "Summarize this exchange into a short 2 to 5 word chat title. Return ONLY the title with no quotes or trailing punctuation.\n\nUser: \(String(userPrompt.prefix(200)))\nAssistant: \(String(assistantReply.prefix(250)))"\n        let titleOptions = AIRequestOptions(\n            apiKey: options.apiKey,\n            providerKind: options.providerKind,\n            customBaseURL: options.customBaseURL,\n            enableGoogleSearch: false,\n            modelName: options.modelName,\n            systemInstruction: "You generate concise 2-5 word conversation titles.",\n            contextWindowLimit: 2,\n            timeoutSeconds: 20,\n            preferStreaming: false,\n            maxRetries: 0\n        )\n\n        Task { [weak self] in\n            guard let self else { return }\n            do {\n                let rawTitle = try await self.aiService.sendMessage(\n                    prompt: titlePrompt,\n                    images: [],\n                    history: [],\n                    options: titleOptions,\n                    onEvent: { _ in }\n                )\n                let cleaned = rawTitle\n                    .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"'.:")))\n                if !cleaned.isEmpty,\n                   let idx = self.conversations.firstIndex(where: { $0.id == conversationId }),\n                   self.conversations[idx].title == "New Chat" {\n                    self.conversations[idx].title = String(cleaned.prefix(50))\n                    self.persistNow()\n                }\n            } catch {\n                self.autoTitleIfNeeded(conversationId: conversationId, firstPrompt: userPrompt)\n                self.persistNow()\n            }\n        }\n    }\n\n    private func autoTitleIfNeeded(conversationId: UUID, firstPrompt: String) {\n        guard let index = conversations.firstIndex(where: { $0.id == conversationId }),\n              conversations[index].title == "New Chat" else {\n            return\n        }\n        let words = firstPrompt.split(separator: " ").prefix(6).joined(separator: " ")\n        let candidate = String(words.prefix(40)).trimmingCharacters(in: .whitespacesAndNewlines)\n        if !candidate.isEmpty {\n            conversations[index].title = candidate\n        }\n    }\n}