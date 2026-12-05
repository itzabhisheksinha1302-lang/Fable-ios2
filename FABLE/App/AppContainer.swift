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

    init() {
        let settingsStore = SettingsStore()
        let networkMonitor = NetworkMonitor()
        let conversationStore = ConversationStore()
        let attachmentManager = AttachmentManager()
        let aiClient = FableHTTPClient(networkMonitor: networkMonitor)
        let router = AppRouter()

        self.settingsStore = settingsStore
        self.networkMonitor = networkMonitor
        self.conversationStore = conversationStore
        self.attachmentManager = attachmentManager
        self.aiClient = aiClient
        self.router = router
        self.chatViewModel = ChatViewModel(
            aiService: aiClient,
            conversationStore: conversationStore,
            settingsStore: settingsStore,
            networkMonitor: networkMonitor,
            attachmentManager: attachmentManager
        )
    }

    func handleSceneBackground() {
        chatViewModel.persistNow()
        chatViewModel.cleanupOrphanedAttachments()
    }

    func handleMemoryWarning() {
        chatViewModel.persistNow()
    }
}
