import SwiftUI

/// Active conversation view matching the hand-drawn mockups (Scanned Documents.pdf p.3 & p.4):
/// User bubbles on right, Fable animated lifecycle header ("Working..."/"Fabricating..."/"Articulating...")
/// or completed "Worked for Xm Ys >" on left, interactive choice cards, context actions, and Find-in-chat.
struct ChatView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var networkMonitor: NetworkMonitor

    var body: some View {
        VStack(spacing: 0) {
            if !networkMonitor.isOnline {
                offlineBanner
            }

            if router.showingFindInChat {
                findInChatBar
            }

            if viewModel.isActiveConversationLockedOut {
                lockedOverlay
            } else {
                messagesList
            }

            if let error = viewModel.bannerError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundColor(.orange)
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    Spacer()
                    Button {
                        viewModel.bannerError = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.secondary)
                    }
                    .accessibilityLabel("Dismiss error")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .fableGlass(radius: 16, tint: .orange)
                .padding(.horizontal, 14)
                .padding(.bottom, 6)
            }

            if !viewModel.isActiveConversationLockedOut {
                ComposerView(onSend: {
                    viewModel.sendDraft()
                })
            }
        }
    }

    private var offlineBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
                .font(.system(size: 12, weight: .semibold))
            Text("Offline · Saved chats and drafts remain available")
                .font(.system(size: 12, weight: .medium))
            Spacer()
        }
        .foregroundColor(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .fableGlass(radius: 14)
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
    }

    private var findInChatBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.secondary)
            TextField("Find in chat...", text: $viewModel.searchQueryInChat)
                .font(.system(size: 14))
                .textInputAutocapitalization(.never)
            if !viewModel.searchQueryInChat.isEmpty {
                Button { viewModel.searchQueryInChat = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.secondary)
                }
            }
            Button("Done") {
                viewModel.searchQueryInChat = ""
                router.showingFindInChat = false
            }
            .font(.system(size: 13.5, weight: .semibold))
            .foregroundColor(FablePalette.blue)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .fableGlassCapsule()
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    private var lockedOverlay: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "lock.fill")
                .font(.system(size: 36))
                .foregroundColor(.secondary)
            Text("This conversation is locked")
                .font(.system(size: 18, weight: .semibold, design: .rounded))
            Button {
                viewModel.unlockActiveConversation()
            } label: {
                Text("Unlock Conversation")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .frame(height: 44)
                    .fablePrimaryPill(radius: 22)
            }
            .buttonStyle(FablePressStyle())
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                LazyVStack(spacing: 18) {
                    if viewModel.currentConversationMessages.isEmpty {
                        Text(viewModel.searchQueryInChat.isEmpty
                             ? "Send a message to start this conversation."
                             : "No messages match '\(viewModel.searchQueryInChat)'.")
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                            .padding(.top, 48)
                    } else {
                        ForEach(viewModel.currentConversationMessages) { message in
                            messageRow(message)
                                .id(message.id)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 18)
            }
            .onChange(of: viewModel.currentConversationMessages.count) { _ in
                if let last = viewModel.currentConversationMessages.last {
                    withAnimation(.easeOut(duration: 0.22)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func messageRow(_ message: ChatMessage) -> some View {
        if message.role == .user {
            userMessageView(message)
        } else {
            assistantMessageView(message)
        }
    }

    private func userMessageView(_ message: ChatMessage) -> some View {
        VStack(alignment: .trailing, spacing: 6) {
            if !message.attachments.isEmpty {
                attachmentsGrid(message.attachments)
            }

            HStack {
                Spacer(minLength: 48)
                Text(message.content)
                    .font(.system(size: 15.5))
                    .foregroundColor(.primary)
                    .textSelection(.enabled)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 11)
                    .fableGlass(radius: 22, tint: FablePalette.blue)
                    .contextMenu { messageContextMenu(message) }
            }

            if message.status == .queued {
                HStack(spacing: 6) {
                    Text("Saved offline · Queued")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    if networkMonitor.isOnline {
                        Button("Send now") {
                            viewModel.retryMessage(message)
                        }
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                    }
                }
                .padding(.trailing, 4)
            }
        }
    }

    private func assistantMessageView(_ message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // Top status / activity header matching hand-drawn mockup
            Button {
                router.inspectingActivityMessageId = message.id
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    router.showingActivitySheet = true
                }
            } label: {
                HStack(spacing: 8) {
                    FableActivityMark(isActive: message.status.isInFlight)
                    if message.status.isInFlight {
                        Text(message.status.activeLabel)
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundColor(.primary)
                    } else if let elapsed = message.formattedElapsed {
                        Text("Worked for \(elapsed)")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    } else {
                        Text("Fable")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Inspect request activity")

            if !message.content.isEmpty {
                Text(message.content)
                    .font(.system(size: 15.5))
                    .foregroundColor(.primary)
                    .lineSpacing(4)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contextMenu { messageContextMenu(message) }
            }

            if let card = message.interactiveCard {
                interactiveCardView(card, message: message)
            }

            if message.status == .failed || message.status == .cancelled {
                VStack(alignment: .leading, spacing: 8) {
                    Text(message.errorMessage ?? (message.status == .cancelled ? "Generation cancelled." : "Request failed."))
                        .font(.system(size: 13))
                        .foregroundColor(message.status == .failed ? .red : .secondary)

                    HStack(spacing: 12) {
                        Button {
                            viewModel.retryMessage(message)
                        } label: {
                            Label("Retry", systemImage: "arrow.clockwise")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(FablePalette.blue)
                        }
                        .accessibilityLabel("Retry failed request")

                        Button {
                            viewModel.deleteMessage(message)
                        } label: {
                            Label("Dismiss", systemImage: "trash")
                                .font(.system(size: 13))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                .padding(12)
                .fableGlass(radius: 16)
            }
        }
        .padding(.trailing, 18)
    }

    private func interactiveCardView(_ card: InteractiveChoiceCard, message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(card.prompt)
                .font(.system(size: 16, weight: .semibold, design: .rounded))

            ForEach(card.options, id: \.self) { option in
                let isSelected = card.selectedOption == option
                Button {
                    guard !card.isSubmitted else { return }
                    viewModel.submitInteractiveChoice(
                        messageId: message.id,
                        conversationId: message.conversationId,
                        option: option
                    )
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(isSelected ? FablePalette.blue : .secondary)
                        Text(option)
                            .font(.system(size: 14.5, weight: .medium))
                            .foregroundColor(.primary)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .background(
                        isSelected ? FablePalette.blue.opacity(0.12) : Color.primary.opacity(0.05),
                        in: Capsule()
                    )
                }
                .buttonStyle(FablePressStyle())
                .disabled(card.isSubmitted)
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
    }

    private func attachmentsGrid(_ attachments: [AttachmentItem]) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 48)
            ForEach(attachments) { att in
                if att.kind == .image,
                   let thumb = ImageProcessor.thumbnail(at: viewModel.fileURL(for: att), maxPixelSize: 220) {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 96, height: 96)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(Color.white.opacity(0.4), lineWidth: 0.8)
                        )
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: att.kind == .pdf ? "doc.richtext" : "doc.text")
                            .foregroundColor(FablePalette.blue)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(att.fileName)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                            Text(att.formattedSize)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .fableGlass(radius: 14)
                }
            }
        }
    }

    @ViewBuilder
    private func messageContextMenu(_ message: ChatMessage) -> some View {
        Button {
            viewModel.copyMessage(message)
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
        }

        Button {
            router.presentShare(text: message.content)
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
        }

        if message.role == .assistant && !message.content.isEmpty {
            Button {
                viewModel.addWorkItem(
                    title: viewModel.activeConversation?.title ?? "Saved Reply",
                    body: message.content,
                    category: .snippet,
                    sourceConversationId: message.conversationId
                )
            } label: {
                Label("Save to Work", systemImage: "bookmark")
            }
        }

        if message.status == .failed || message.status == .queued {
            Button {
                viewModel.retryMessage(message)
            } label: {
                Label("Retry", systemImage: "arrow.clockwise")
            }
        }

        Button(role: .destructive) {
            viewModel.deleteMessage(message)
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }
}
