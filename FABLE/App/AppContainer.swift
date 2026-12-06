import Foundation

@MainActor
final class AppContainer: ObservableObject {
    let settingsStore: SettingsStore
    let networkMonitor: NetworkMonitor
    let conversationStore: ConversationStore
    let attachmentManager: AttachmentManager
    let aiClient: AIServiceProtocol
    let router: AppRouter
    let chatViewModel: ChatViewModel
    let outreachService: OutreachService
    let voiceService: VoiceInputService
    let mascotStore: MascotChatStore

    init() {
        let settingsStore = SettingsStore()
        let networkMonitor = NetworkMonitor()
        let conversationStore = ConversationStore()
        let attachmentManager = AttachmentManager()
        let aiClient = GeminiAPIClient(networkMonitor: networkMonitor)
        let router = AppRouter()

        self.settingsStore = settingsStore
        self.networkMonitor = networkMonitor
        self.conversationStore = conversationStore
        self.attachmentManager = attachmentManager
        self.aiClient = aiClient
        self.router = router
        self.voiceService = VoiceInputService()
        self.mascotStore = MascotChatStore()
        let outreach = OutreachService(aiService: aiClient, settingsStore: settingsStore, networkMonitor: networkMonitor)
        self.outreachService = outreach
        self.chatViewModel = ChatViewModel(
            aiService: aiClient,
            conversationStore: conversationStore,
            settingsStore: settingsStore,
            networkMonitor: networkMonitor,
            attachmentManager: attachmentManager
        )
        let chatVM = self.chatViewModel
        outreach.registerBackgroundTasks { title, body in
            Task { @MainActor in
                chatVM.addWorkItem(title: title, body: body, category: .task)
            }
        }
    }

    func handleSceneBackground() {
        outreachService.scheduleBackgroundTasksIfNeeded()
        chatViewModel.persistNow()
        chatViewModel.cleanupOrphanedAttachments()
    }

    func handleMemoryWarning() {
        chatViewModel.persistNow()
    }
}
