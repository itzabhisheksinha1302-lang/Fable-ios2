import SwiftUI

enum MainScreen: Equatable {
    case home
    case chat
    case work
    case outreach
    case plugins
    case pluginDetail(FablePlugin)
    case skills
    case connectors
    case customise
    case settings
}

final class AppRouter: ObservableObject {
    @Published var showingSplash: Bool = true
    @Published var currentScreen: MainScreen = .home

    @Published var showingSidebar: Bool = false
    @Published var showingAttachmentPopover: Bool = false
    @Published var showingChatMenuPopover: Bool = false
    @Published var showingActivitySheet: Bool = false
    @Published var showingUploadedFilesSheet: Bool = false
    @Published var showingFindInChat: Bool = false
    @Published var showingRenameAlert: Bool = false
    @Published var showingNewWorkNoteSheet: Bool = false
    @Published var showingShareSheet: Bool = false
    @Published var sharePayloadText: String = ""

    @Published var inspectingActivityMessageId: UUID?

    func closeAllPopovers() {
        showingSidebar = false
        showingAttachmentPopover = false
        showingChatMenuPopover = false
    }

    func presentShare(text: String) {
        sharePayloadText = text
        showingShareSheet = true
    }

    func navigate(to screen: MainScreen) {
        closeAllPopovers()
        currentScreen = screen
    }
}
