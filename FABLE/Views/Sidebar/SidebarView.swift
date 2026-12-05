import SwiftUI

/// Slide-out drawer matching the hand-drawn mockup (Scanned Documents.pdf p.2 right):
/// Top: Fable logo + "Fable" + Search icon.
/// Middle: Circular-icon nav rows (Home, Work, Settings) + "Chats" section with saved threads.
/// Bottom: Liquid Glass [Chat] new-chat pill + User Initials circle + Settings icon.
struct SidebarView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter

    @State private var showingSearchField = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header: Fable logo + title + search button
            HStack(spacing: 10) {
                FableMark(strokeOnly: true, lineWidth: 2.0)
                    .frame(width: 26, height: 26)
                Text("Fable")
                    .font(.system(size: 21, weight: .semibold, design: .rounded))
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
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .accessibilityLabel("Search conversations")
            }
            .padding(.horizontal, 18)
            .padding(.top, 58)
            .padding(.bottom, 14)

            if showingSearchField {
                TextField("Search chats...", text: $viewModel.sidebarSearchQuery)
                    .font(.system(size: 14))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.primary.opacity(0.06), in: Capsule())
                    .padding(.horizontal, 16)
                    .padding(.bottom, 12)
            }

            // Navigation list with circular icons matching sketch
            VStack(spacing: 4) {
                navRow(title: "Home", symbol: "house", active: router.currentScreen == .home) {
                    router.navigate(to: .home)
                }
                navRow(title: "Work", symbol: "square.grid.2x2", active: router.currentScreen == .work) {
                    router.navigate(to: .work)
                }
                navRow(title: "Settings", symbol: "gearshape", active: router.currentScreen == .settings) {
                    router.navigate(to: .settings)
                }
            }
            .padding(.horizontal, 10)

            Divider().opacity(0.35).padding(.vertical, 14)

            Text("Chats")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 4) {
                    if viewModel.sortedConversations.isEmpty {
                        Text("No saved conversations yet.")
                            .font(.system(size: 13))
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                    } else {
                        ForEach(viewModel.sortedConversations) { conv in
                            conversationRow(conv)
                        }
                    }
                }
                .padding(.horizontal, 10)
            }

            Spacer(minLength: 8)

            // Bottom bar matching sketch: [ Chat ] pill + Initials avatar + Settings icon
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
                        .background(Color.primary.opacity(0.08), in: Circle())
                }
                .accessibilityLabel("Profile and Settings")
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
            .padding(.top, 10)
        }
        .frame(width: min(UIScreen.main.bounds.width * 0.80, 310))
        .background(.regularMaterial)
        .ignoresSafeArea()
    }

    private func navRow(title: String, symbol: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(active ? FablePalette.blue : .primary)
                    .frame(width: 30, height: 30)
                    .background(
                        active ? FablePalette.blue.opacity(0.14) : Color.primary.opacity(0.06),
                        in: Circle()
                    )
                Text(title)
                    .font(.system(size: 15, weight: active ? .semibold : .medium))
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(active ? Color.primary.opacity(0.05) : Color.clear, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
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
            .padding(.vertical, 10)
            .background(isSelected ? Color.primary.opacity(0.07) : Color.clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
