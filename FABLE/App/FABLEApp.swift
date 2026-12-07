import SwiftUI

@main
struct FABLEApp: App {
    @StateObject private var container = AppContainer()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(container)
                .environmentObject(container.router)
                .environmentObject(container.settingsStore)
                .environmentObject(container.networkMonitor)
                .environmentObject(container.chatViewModel)
                .environmentObject(container.outreachService)
                .environmentObject(container.voiceService)
                .environmentObject(container.mascotStore)
                .onOpenURL { url in
                    if url.host == "hey-fable" {
                        container.router.showingHeyFableOverlay = true
                        return
                    }
                    handleDeepLink(url)
                }
                .onContinueUserActivity("com.fableai.app.ask") { _ in
                    container.router.showingSplash = false
                    container.chatViewModel.createNewConversation(mode: .chat)
                    container.router.navigate(to: .chat)
                }
                .onContinueUserActivity("com.fableai.app.task") { _ in
                    container.router.showingSplash = false
                    container.chatViewModel.createNewConversation(mode: .task)
                    container.router.navigate(to: .chat)
                }
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .active {
                        container.mascotStore.deliverDueReminders()
                        Task {
                            await container.mascotStore.runAutoPingIfDue(
                                aiService: container.aiClient,
                                settingsStore: container.settingsStore
                            )
                        }
                    } else if newPhase == .background || newPhase == .inactive {
                        container.handleSceneBackground()
                    }
                }
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard url.scheme == "fable" else { return }
        container.router.showingSplash = false

        switch url.host {
        case "task":
            container.chatViewModel.createNewConversation(mode: .task)
            container.router.navigate(to: .chat)
        case "voice":
            container.chatViewModel.createNewConversation(mode: .chat)
            container.router.navigate(to: .chat)
            container.voiceService.toggleRecording { transcript in
                container.chatViewModel.draftText = transcript
            }
        case "share":
            let comps = URLComponents(url: url, resolvingAgainstBaseURL: false)
            let text = comps?.queryItems?.first(where: { $0.name == "text" })?.value ?? ""
            container.chatViewModel.createNewConversation(mode: .chat)
            container.chatViewModel.draftText = text
            container.router.navigate(to: .chat)
        default:
            container.chatViewModel.createNewConversation(mode: .chat)
            container.router.navigate(to: .chat)
        }
    }
}
