import SwiftUI
import UIKit

/// Slide-out drawer with SF Pro typography, circular nav icons for
/// Home, Work, Plugins, Skills, Connectors, Customise, Settings,
/// Chats history, and bottom Liquid Glass [Chat] pill + User Initials.
struct SidebarView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var showingSearchField = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                FableMark()
                    .frame(width: 26, height: 26)
                Text("Fable")
                    .font(.system(size: 21, weight: .semibold))
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showingSearchField.toggle()
                        if !showingSearchField { viewModel.sidebarSearchQuery = "" }
                    }
                } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 34, height: 34)
                        .fableGlassCircle()
                }
                .accessibilityLabel("Search conversations")
            }
            .padding(.horizontal, 18)
            .padding(.top, 56)
            .padding(.bottom, 12)

            if showingSearchField {
                TextField("Search chats...", text: $viewModel.sidebarSearchQuery)
                    .font(.system(size: 14))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .fableGlassCapsule()
                    .padding(.horizontal, 16)
                    .padding(.bottom, 10)
            }

            VStack(spacing: 2) {
                navRow(title: "Home", symbol: "house", active: router.currentScreen == .home) {
                    router.navigate(to: .home)
                }
                navRow(title: "Work", symbol: "square.grid.2x2", active: router.currentScreen == .work) {
                    router.navigate(to: .work)
                }
                navRow(title: "Outreach", symbol: "paperplane", active: router.currentScreen == .outreach) {
                    router.navigate(to: .outreach)
                }
                navRow(title: "Mascots", symbol: "face.smiling", active: isMascotsRoute) {
                    router.navigate(to: .mascots)
                }
                navRow(title: "Plugins", symbol: "puzzlepiece.extension", active: isPluginsRoute) {
                    router.navigate(to: .plugins)
                }
                navRow(title: "Skills", symbol: "sparkles", active: router.currentScreen == .skills) {
                    router.navigate(to: .skills)
                }
                navRow(title: "Connectors", symbol: "link", active: router.currentScreen == .connectors) {
                    router.navigate(to: .connectors)
                }
                navRow(title: "Customise", symbol: "slider.horizontal.3", active: router.currentScreen == .customise) {
                    router.navigate(to: .customise)
                }
            }
            .padding(.horizontal, 10)

            Divider().opacity(0.30).padding(.vertical, 10)

            Text("Chats")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 6)

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 4) {
                    if viewModel.sortedConversations.isEmpty {
                        Text("No saved conversations yet.")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 10)
                    } else {
                        ForEach(viewModel.sortedConversations) { conv in
                            conversationRow(conv)
                        }
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            HStack(spacing: 10) {
                Button {
                    viewModel.createNewConversation()
                    router.navigate(to: .chat)
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: "square.and.pencil")
                            .font(.system(size: 14, weight: .semibold))
                        Text("Chat")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .frame(height: 38)
                    .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Start new chat")

                Spacer()

                Button {
                    router.navigate(to: .settings)
                } label: {
                    Text(settingsStore.settings.displayInitials)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.primary)
                        .frame(width: 36, height: 36)
                        .fableGlassCircle()
                }
                .accessibilityLabel("Profile and Settings")

                Button {
                    router.navigate(to: .settings)
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 36, height: 36)
                        .fableGlassCircle()
                }
                .accessibilityLabel("Settings")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 26)
            .padding(.top, 10)
        }
        .frame(width: min(UIScreen.main.bounds.width * 0.80, 310))
        .background(.regularMaterial)
        .ignoresSafeArea()
    }

    private var isMascotsRoute: Bool {
        switch router.currentScreen {
        case .mascots, .mascotChat, .mascotGroup: return true
        default: return false
        }
    }

    private var isPluginsRoute: Bool {
        switch router.currentScreen {
        case .plugins, .pluginDetail: return true
        default: return false
        }
    }

    private func navRow(title: String, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(active ? FablePalette.blue : .primary)
                    .frame(width: 30, height: 30)
                    .background(
                        active ? FablePalette.blue.opacity(0.15) : Color.primary.opacity(0.07),
                        in: Circle()
                    )
                Text(title)
                    .font(.system(size: 15, weight: active ? .semibold : .medium))
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(active ? Color.primary.opacity(0.06) : Color.clear, in: Capsule())
        }
        .buttonStyle(FablePressStyle())
    }

    private func conversationRow(_ conv: Conversation) -> some View {
        let isSelected = viewModel.activeConversationId == conv.id && router.currentScreen == .chat
        return Button {
            viewModel.selectConversation(conv.id)
            router.navigate(to: .chat)
        } label: {
            HStack(spacing: 8) {
                if conv.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundColor(FablePalette.blue)
                }
                if conv.isLocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                }
                Text(conv.title)
                    .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(.primary)
                    .lineLimit(1)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(isSelected ? Color.primary.opacity(0.08) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .contextMenu {
            Button(role: .destructive) {
                viewModel.deleteConversation(conv.id)
            } label: {
                Label("Delete Chat", systemImage: "trash")
            }
        }
    }
}
