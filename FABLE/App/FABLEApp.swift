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
                .onChange(of: scenePhase) { newPhase in
                    if newPhase == .background || newPhase == .inactive {
                        container.handleSceneBackground()
                    }
                }
        }
    }
}
