import Foundation\nimport Combine\nimport UIKit\nimport LocalAuthentication\nimport UserNotifications\n\n@MainActor\nfinal class ChatViewModel: ObservableObject {\n    @Published private(set) var conversations: [Conversation] = []\n    @Published var activeConversationId: UUID?\n    @Published private(set) var workItems: [WorkItem] = []\n\n    @Published var draftText: String = ""\n    @Published var pendingAttachments: [AttachmentItem] = []\n    @Published var selectedMode: ConversationMode = .chat\n    @Published var thinkHarderEnabled: Bool = false\n    @Published var searchQueryInChat: String = ""\n    @Published var sidebarSearchQuery: String = ""\n    @Published var bannerError: String?\n    @Published private(set) var activeRequestConversationIds: Set<UUID> = []\n    @Published private(set) var unlockedConversationIds: Set<UUID> = []\n    @Published var taskBrowserURL: URL?\n    @Published var showingTaskPiP: Bool = false\n\n    private let aiService: AIServiceProtocol\n    private let conversationStore: ConversationStoring\n    private let settingsStore: SettingsStore\n    private let networkMonitor: NetworkMonitoring\n    private let attachmentManager: AttachmentManager\n\n    private var activeTasks: [UUID: Task<Void, Never>] = [:]\n    private let persistenceQueue = DispatchQueue(label: "com.fableai.persistence", qos: .utility)\n    private var lastStreamUpdateAt: Date = .distantPast\n\n    init(\n        aiService: AIServiceProtocol,\n        conversationStore: ConversationStoring,\n        settingsStore: SettingsStore,\n        networkMonitor: NetworkMonitoring,\n        attachmentManager: AttachmentManager\n    ) {\n        self.aiService = aiService\n        self.conversationStore = conversationStore\n        self.settingsStore = settingsStore\n        self.networkMonitor = networkMonitor\n        self.attachmentManager = attachmentManager\n        self.thinkHarderEnabled = settingsStore.settings.thinkHarderDefault\n\n        restorePersistedState()\n    }\n\n    // MARK: - Computed Properties\n\n    var activeConversation: Conversation? {\n        guard let id = activeConversationId else { return nil }\n        return conversations.first(where: { $0.id == id })\n    }\n\n    var sortedConversations: [Conversation] {\n        let persistent = conversations.filter { !$0.isTemporary }\n        let query = sidebarSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()\n        let filtered: [Conversation]\n        if query.isEmpty {\n            filtered = persistent\n        } else {\n            filtered = persistent.filter { conv in\n                conv.title.lowercased().contains(query) ||\n                conv.messages.contains(where: { $0.content.lowercased().contains(query) })\n            }\n        }\n        return filtered.sorted { lhs, rhs in\n            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }\n            return lhs.updatedAt > rhs.updatedAt\n        }\n    }\n\n    var isCurrentConversationLoading: Bool {\n        guard let id = activeConversationId else { return false }\n        return activeRequestConversationIds.contains(id)\n    }\n\n    var currentConversationMessages: [ChatMessage] {\n        guard let conv = activeConversation else { return [] }\n        let query = searchQueryInChat.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()\n        guard !query.isEmpty else { return conv.messages }\n        return conv.messages.filter { $0.content.lowercased().contains(query) }\n    }\n\n    var isActiveConversationLockedOut: Bool {\n        guard let conv = activeConversation else { return false }\n        return conv.isLocked && !unlockedConversationIds.contains(conv.id)\n    }\n\n    var greetingText: String {\n        let hour = Calendar.current.component(.hour, from: Date())\n        let prefix: String\n        if hour < 12 { prefix = "Morning" }\n        else if hour < 17 { prefix = "Afternoon" }\n        else { prefix = "Evening" }\n\n        let name = settingsStore.settings.userName.trimmingCharacters(in: .whitespacesAndNewlines)\n        return name.isEmpty ? "\(prefix)!" : "\(prefix), \(name)!"\n    }\n\n    var homeStatusSummary: String {\n        if !networkMonitor.isOnline {\n            return "Offline · \(sortedConversations.count) saved chat\(sortedConversations.count == 1 ? "" : "s")"\n        }\n        if !settingsStore.hasAPIKeyConfigured {\n            return "Add Gemini API key in Settings"\n        }\n        let totalMessages = sortedConversations.reduce(0) { $0 + $1.messages.count }\n        return "\(settingsStore.settings.geminiModel) · \(sortedConversations.count) chat\(sortedConversations.count == 1 ? "" : "s") · \(totalMessages) msgs"\n    }\n\n    // MARK: - Persistence & Lifecycle\n\n    private func restorePersistedState() {\n        let loaded = conversationStore.loadState()\n        self.conversations = loaded.conversations\n        self.workItems = loaded.workItems\n        if let savedActiveId = loaded.activeConversationId,\n           loaded.conversations.contains(where: { $0.id == savedActiveId }) {\n            self.activeConversationId = savedActiveId\n            if let conv = activeConversation {\n                self.draftText = conv.draftText\n                self.selectedMode = conv.mode\n            }\n        }\n    }\n\n    func persistNow() {\n        saveActiveDraftToConversation()\n        let persistentConversations = conversations.filter { !$0.isTemporary }\n        let persistentActiveId = persistentConversations.contains(where: { $0.id == activeConversationId })\n            ? activeConversationId\n            : persistentConversations.first?.id\n        let workSnapshot = workItems\n        let store = conversationStore\n        persistenceQueue.async {\n            try? store.saveState(\n                conversations: persistentConversations,\n                workItems: workSnapshot,\n                activeConversationId: persistentActiveId\n            )\n        }\n    }\n\n    func cleanupOrphanedAttachments() {\n        var referenced = Set<String>()\n        for conv in conversations {\n            for msg in conv.messages {\n                for att in msg.attachments {\n                    referenced.insert(att.storedRelativePath)\n                }\n            }\n        }\n        for att in pendingAttachments {\n            referenced.insert(att.storedRelativePath)\n        }\n        for item in workItems {\n            if let path = item.attachmentRelativePath {\n                referenced.insert(path)\n            }\n        }\n        attachmentManager.cleanupOrphanedFiles(referencedPaths: referenced)\n    }\n\n    // MARK: - Conversation Management\n\n    @discardableResult\n    func createNewConversation(mode: ConversationMode? = nil, temporary: Bool = false) -> Conversation {\n        saveActiveDraftToConversation()\n        let conv = Conversation(\n            title: temporary ? "Temporary Chat" : "New Chat",\n            isTemporary: temporary,\n            mode: mode ?? selectedMode\n        )\n        conversations.insert(conv, at: 0)\n        activeConversationId = conv.id\n        draftText = ""\n        pendingAttachments = []\n        searchQueryInChat = ""\n        bannerError = nil\n        if !temporary {\n            persistNow()\n        }\n        return conv\n    }\n\n    func selectConversation(_ id: UUID) {\n        guard id != activeConversationId else { return }\n        saveActiveDraftToConversation()\n        activeConversationId = id\n        searchQueryInChat = ""\n        bannerError = nil\n        if let conv = activeConversation {\n            draftText = conv.draftText\n            selectedMode = conv.mode\n        }\n        persistNow()\n    }\n\n    func renameActiveConversation(to newTitle: String) {\n        let cleaned = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)\n        guard !cleaned.isEmpty, let index = activeConversationIndex else { return }\n        conversations[index].title = String(cleaned.prefix(80))\n        conversations[index].updatedAt = Date()\n        persistNow()\n    }\n\n    func togglePinActiveConversation() {\n        guard let index = activeConversationIndex else { return }\n        conversations[index].isPinned.toggle()\n        conversations[index].updatedAt = Date()\n        persistNow()\n    }\n\n    func toggleLockActiveConversation() {\n        guard let index = activeConversationIndex else { return }\n        let convId = conversations[index].id\n        conversations[index].isLocked.toggle()\n        if conversations[index].isLocked {\n            unlockedConversationIds.remove(convId)\n        } else {\n            unlockedConversationIds.insert(convId)\n        }\n        persistNow()\n    }\n\n    func unlockActiveConversation() {\n        guard let conv = activeConversation else { return }\n        let context = LAContext()\n        var error: NSError?\n        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {\n            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Unlock '\(conv.title)'") { [weak self] success, _ in\n                Task { @MainActor in\n                    if success {\n                        self?.unlockedConversationIds.insert(conv.id)\n                    } else {\n                        self?.bannerError = "Authentication cancelled. Conversation remains locked."\n                    }\n                }\n            }\n        } else {\n            unlockedConversationIds.insert(conv.id)\n        }\n    }\n\n    func clearActiveConversationHistory() {\n        guard let index = activeConversationIndex else { return }\n        let convId = conversations[index].id\n        cancelGeneration(for: convId)\n        for msg in conversations[index].messages {\n            for att in msg.attachments {\n                attachmentManager.removeAttachment(att)\n            }\n        }\n        conversations[index].messages = []\n        conversations[index].updatedAt = Date()\n        persistNow()\n    }\n\n    func deleteConversation(_ id: UUID) {\n        cancelGeneration(for: id)\n        if let index = conversations.firstIndex(where: { $0.id == id }) {\n            let removed = conversations.remove(at: index)\n            for msg in removed.messages {\n                for att in msg.attachments {\n                    attachmentManager.removeAttachment(att)\n                }\n            }\n        }\n        if activeConversationId == id {\n            activeConversationId = conversations.first?.id\n            draftText = activeConversation?.draftText ?? ""\n        }\n        persistNow()\n    }\n\n    func deleteAllData() {\n        for id in activeTasks.keys {\n            cancelGeneration(for: id)\n        }\n        conversations = []\n        workItems = []\n        activeConversationId = nil\n        draftText = ""\n        pendingAttachments = []\n        attachmentManager.removeAllAttachments()\n        try? conversationStore.clearAll()\n    }\n\n    // MARK: - Attachments\n\n    func attachImage(_ image: UIImage) {\n        bannerError = nil\n        do {\n            let item = try attachmentManager.storeImage(image)\n            pendingAttachments.append(item)\n        } catch {\n            bannerError = error.localizedDescription\n        }\n    }\n\n    func attachDocuments(from urls: [URL]) {\n        bannerError = nil\n        for url in urls {\n            do {\n                let item = try attachmentManager.importDocument(from: url)\n                pendingAttachments.append(item)\n            } catch {\n                bannerError = error.localizedDescription\n            }\n        }\n    }\n\n    func removePendingAttachment(_ item: AttachmentItem) {\n        pendingAttachments.removeAll(where: { $0.id == item.id })\n        attachmentManager.removeAttachment(item)\n    }\n\n    func fileURL(for attachment: AttachmentItem) -> URL {\n        attachmentManager.fileURL(for: attachment)\n    }\n\n    // MARK: - Sending, Streaming, Retry, Cancellation\n\n    func sendNewConversationFromHome() {\n        let textToKeep = draftText\n        let attachmentsToKeep = pendingAttachments\n        createNewConversation(mode: selectedMode)\n        draftText = textToKeep\n        pendingAttachments = attachmentsToKeep\n        sendDraft()\n    }\n\n    func sendDraft() {\n        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)\n        guard !trimmed.isEmpty || !pendingAttachments.isEmpty else { return }\n\n        let conversationId: UUID\n        if let existing = activeConversationId, conversations.contains(where: { $0.id == existing }) {\n            conversationId = existing\n        } else {\n            let created = createNewConversation(mode: selectedMode)\n            conversationId = created.id\n        }\n\n        guard !activeRequestConversationIds.contains(conversationId) else {\n            bannerError = AIServiceError.duplicateRequest.localizedDescription\n            return\n        }\n\n        let attachmentsToSend = pendingAttachments\n        let messageText = trimmed.isEmpty ? "Attached \(attachmentsToSend.count) file(s)" : trimmed\n\n        draftText = ""\n        pendingAttachments = []\n        bannerError = nil\n\n        let userMessage = ChatMessage(\n            conversationId: conversationId,\n            role: .user,\n            content: messageText,\n            status: networkMonitor.isOnline ? .completed : .queued,\n            attachments: attachmentsToSend\n        )\n\n        appendMessage(userMessage, to: conversationId)\n        if !networkMonitor.isOnline {\n            autoTitleIfNeeded(conversationId: conversationId, firstPrompt: messageText)\n        }\n        persistNow()\n\n        guard networkMonitor.isOnline else {\n            bannerError = AIServiceError.offline.localizedDescription\n            return\n        }\n\n        dispatchAIRequest(for: conversationId, triggeredBy: userMessage)\n    }\n\n    func retryMessage(_ message: ChatMessage) {\n        let convId = message.conversationId\n        guard !activeRequestConversationIds.contains(convId) else { return }\n        guard networkMonitor.isOnline else {\n            bannerError = AIServiceError.offline.localizedDescription\n            return\n        }\n        bannerError = nil\n\n        if message.role == .user {\n            updateMessage(message.id, in: convId) { msg in\n                msg.status = .completed\n                msg.errorMessage = nil\n            }\n            dispatchAIRequest(for: convId, triggeredBy: message)\n        } else if let convIndex = conversations.firstIndex(where: { $0.id == convId }),\n                  let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == message.id }) {\n            let precedingUser = conversations[convIndex].messages[..<msgIndex].last(where: { $0.role == .user })\n            conversations[convIndex].messages.remove(at: msgIndex)\n            persistNow()\n            if let userMsg = precedingUser {\n                dispatchAIRequest(for: convId, triggeredBy: userMsg)\n            }\n        }\n    }\n\n    func cancelActiveGeneration() {\n        guard let convId = activeConversationId else { return }\n        cancelGeneration(for: convId)\n    }\n\n    func cancelGeneration(for conversationId: UUID) {\n        activeTasks[conversationId]?.cancel()\n        activeTasks[conversationId] = nil\n        activeRequestConversationIds.remove(conversationId)\n\n        if let convIndex = conversations.firstIndex(where: { $0.id == conversationId }),\n           let lastIdx = conversations[convIndex].messages.indices.last,\n           conversations[convIndex].messages[lastIdx].role == .assistant,\n           conversations[convIndex].messages[lastIdx].status.isInFlight {\n            conversations[convIndex].messages[lastIdx].status = .cancelled\n            conversations[convIndex].messages[lastIdx].errorMessage = "Generation cancelled."\n            persistNow()\n        }\n    }\n\n    func deleteMessage(_ message: ChatMessage) {\n        guard let convIndex = conversations.firstIndex(where: { $0.id == message.conversationId }) else { return }\n        for att in message.attachments {\n            attachmentManager.removeAttachment(att)\n        }\n        conversations[convIndex].messages.removeAll(where: { $0.id == message.id })\n        conversations[convIndex].updatedAt = Date()\n        persistNow()\n    }\n\n    func setFeedback(_ feedback: MessageFeedback, for message: ChatMessage) {\n        updateMessage(message.id, in: message.conversationId) { msg in\n            msg.feedback = (msg.feedback == feedback) ? nil : feedback\n        }\n        persistNow()\n    }\n\n    func editAndResendMessage(_ message: ChatMessage) {\n        guard let convIndex = conversations.firstIndex(where: { $0.id == message.conversationId }),\n              let msgIndex = conversations[convIndex].messages.firstIndex(where: { $0.id == message.id }) else {\n            return\n        }\n        cancelGeneration(for: message.conversationId)\n        draftText = message.content\n        conversations[convIndex].messages.removeSubrange(msgIndex...)\n        conversations[convIndex].updatedAt = Date()\n        persistNow()\n    }\n\n    func updateWorkItem(_ item: WorkItem, title: String, body: String) {\n        guard let idx = workItems.firstIndex(where: { $0.id == item.id }) else { return }\n        workItems[idx].title = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Untitled" : title\n        workItems[idx].body = body\n        workItems[idx].updatedAt = Date()\n        persistNow()\n    }\n\n    private func notifyTaskCompleted(title: String) {\n        let center = UNUserNotificationCenter.current()\n        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in\n            guard granted else { return }\n            let content = UNMutableNotificationContent()\n            content.title = "FABLE Task Completed"\n            content.body = title\n            content.sound = .default\n            let req = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)\n            center.add(req)\n        }\n    }\n\n    func copyMessage(_ message: ChatMessage) {\n        UIPasteboard.general.string = message.content\n    }\n\n    func submitInteractiveChoice(messageId: UUID, conversationId: UUID, option: String) {\n        updateMessage(messageId, in: conversationId) { msg in\n            msg.interactiveCard?.selectedOption = option\n            msg.interactiveCard?.isSubmitted = true\n        }\n        persistNow()\n        draftText = option\n        sendDraft()\n    }\n\n    // MARK: - Work Items\n\n    func addWorkItem(title: String, body: String, category: WorkItemCategory = .note, sourceConversationId: UUID? = nil) {\n        let cleanedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)\n        let cleanedBody = body.trimmingCharacters(in: .whitespacesAndNewlines)\n        guard !cleanedTitle.isEmpty || !cleanedBody.isEmpty else { return }\n        let item = WorkItem(\n            title: cleanedTitle.isEmpty ? "Untitled Note" : cleanedTitle,\n            body: cleanedBody,\n            category: category,\n            sourceConversationId: sourceConversationId\n        )\n        workItems.insert(item, at: 0)\n        persistNow()\n    }\n\n    func deleteWorkItem(_ id: UUID) {\n        workItems.removeAll(where: { $0.id == id })\n        persistNow()\n    }\n\n    // MARK: - Internal AI Pipeline\n\n    private func dispatchAIRequest(for conversationId: UUID, triggeredBy userMessage: ChatMessage) {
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
            4. Stacked Spec Cards: [FABLE_CARDS: {"heading":"Heading","items":[{"icon":"sparkles","title":"Item","detail":"Description"}]}]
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
            parts.append("User custom instructions:
\(custom)")
        }

        for skill in FableSkill.catalog where settingsStore.settings.enabledSkillIds.contains(skill.id) {
            parts.append(skill.instructionFragment)
        }

        let installedPlugins = FablePlugin.catalog.filter { settingsStore.settings.installedPluginIds.contains($0.id) }
        if !installedPlugins.isEmpty {
            let names = installedPlugins.map(\.name).joined(separator: ", ")
            parts.append("Installed user plugins: \(names). Help draft structured outputs tailored to these tools when @-mentioned.")
        }

        if !settingsStore.customConnectors.isEmpty {
            let connList = settingsStore.customConnectors.map { "\($0.name) (\($0.mcpURL))" }.joined(separator: ", ")
            parts.append("Configured MCP connectors: \(connList).")
        }

        return parts.joined(separator: "

")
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
            content += "

[System hint: Format the quiz question using [FABLE_CHOICES: {\"prompt\":\"Question?\",\"options\":[\"Option A\",\"Option B\",\"Option C\",\"Option D\"]}] so the native quiz card appears.]"
        }
        sections.append(content)

        for att in message.attachments {
            if let extracted = att.extractedText, !extracted.isEmpty {
                sections.append("
--- Attached Document: \(att.fileName) ---
\(extracted)
--- End Document ---")
            }
        }
        return sections.joined(separator: "
")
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
        let titlePrompt = "Summarize this exchange into a short 2 to 5 word chat title. Return ONLY the title with no quotes or trailing punctuation.

User: \(String(userPrompt.prefix(200)))
Assistant: \(String(assistantReply.prefix(250)))"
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
