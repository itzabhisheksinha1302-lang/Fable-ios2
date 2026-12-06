import SwiftUI

/// Active conversation view with Editorial Serif / SF Pro AI responses,
/// Markdown tables, stacked info cards, source pills, virtual graphs,
/// floating scroll-to-bottom button, and full-screen image viewer.
struct ChatView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var voiceService: VoiceInputService

    @State private var fullScreenImage: UIImage?
    @State private var pendingQuizSelections: [UUID: String] = [:]
    @State private var copiedMessageId: UUID?
    @State private var showScrollToBottomButton = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
        VStack(spacing: 0) {
            if viewModel.activeConversation?.isTemporary == true {
                temporaryBanner
            }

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
        }

        if (viewModel.activeConversation?.mode == .task || viewModel.selectedMode == .task),
           viewModel.showingTaskPiP,
           let pipURL = viewModel.taskBrowserURL {
            TaskBrowserPiPView(
                url: pipURL,
                isActive: viewModel.isCurrentConversationLoading,
                onClose: {
                    withAnimation(FableMotion.bouncy) {
                        viewModel.showingTaskPiP = false
                    }
                }
            )
            .padding(.top, 60)
            .padding(.trailing, 14)
            .zIndex(5)
        }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !viewModel.isActiveConversationLockedOut {
                VStack(spacing: 6) {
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
                        .fableGlassCapsule(tint: .orange)
                        .padding(.horizontal, 14)
                    }

                    ComposerView(onSend: {
                        viewModel.sendDraft()
                    })
                }
            }
        }
        .fullScreenCover(isPresented: Binding(
            get: { fullScreenImage != nil },
            set: { if !$0 { fullScreenImage = nil } }
        )) {
            if let img = fullScreenImage {
                FullScreenImageViewer(
                    image: img,
                    onDismiss: { fullScreenImage = nil },
                    onShare: {
                        fullScreenImage = nil
                        router.presentShare(text: "Shared image from FABLE")
                    }
                )
            }
        }
    }

    private var temporaryBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "eye.slash")
                .font(.system(size: 12, weight: .semibold))
            Text("Temporary Chat · Not saved to history")
                .font(.system(size: 12, weight: .medium))
            Spacer()
        }
        .foregroundColor(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .fableGlassCapsule()
        .padding(.horizontal, 14)
        .padding(.bottom, 6)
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
        .fableGlassCapsule()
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
        .padding(.horizontal, 14)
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
                .font(.system(size: 18, weight: .semibold))
            Button {
                viewModel.unlockActiveConversation()
            } label: {
                Text("Unlock Conversation")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 24)
                    .frame(height: 44)
                    .fablePrimaryPill()
            }
            .buttonStyle(FablePressStyle())
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var messagesList: some View {
        ScrollViewReader { proxy in
            ZStack(alignment: .bottom) {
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

                        Color.clear
                            .frame(height: 1)
                            .id("BOTTOM_ANCHOR")
                            .onAppear { showScrollToBottomButton = false }
                            .onDisappear {
                                if !viewModel.currentConversationMessages.isEmpty {
                                    showScrollToBottomButton = true
                                }
                            }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 64)
                    .padding(.bottom, 18)
                }
                .onChange(of: viewModel.currentConversationMessages.count) { _ in
                    withAnimation(FableMotion.bouncy) {
                        proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                    }
                }

                // Floating scroll-to-bottom circular Liquid Glass button
                if showScrollToBottomButton {
                    Button {
                        withAnimation(FableMotion.bouncy) {
                            proxy.scrollTo("BOTTOM_ANCHOR", anchor: .bottom)
                        }
                    } label: {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 40, height: 40)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())
                    .padding(.bottom, 10)
                    .transition(.scale(scale: 0.85).combined(with: .opacity))
                    .accessibilityLabel("Scroll to bottom")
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
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .fableGlassCapsule(tint: FablePalette.blue)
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
            Button {
                router.inspectingActivityMessageId = message.id
                withAnimation(FableMotion.bouncy) {
                    router.showingActivitySheet = true
                }
            } label: {
                HStack(spacing: 8) {
                    FableActivityMark(isActive: message.status.isInFlight)
                    if message.status.isInFlight {
                        Text(message.activeVerb ?? message.status.activeLabel)
                            .font(.system(size: 14, weight: .medium))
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
                FableMarkdownView(
                    text: message.content,
                    fontStyle: settingsStore.settings.responseFontStyle
                )
                .textSelection(.enabled)
                .contextMenu { messageContextMenu(message) }
            }

            if !message.generatedImages.isEmpty {
                HStack(spacing: 10) {
                    ForEach(message.generatedImages) { att in
                        if let thumb = ImageProcessor.thumbnail(at: viewModel.fileURL(for: att), maxPixelSize: 600) {
                            Button {
                                fullScreenImage = UIImage(contentsOfFile: viewModel.fileURL(for: att).path) ?? thumb
                            } label: {
                                Image(uiImage: thumb)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 260, maxHeight: 260)
                                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                            }
                            .buttonStyle(FablePressStyle())
                        }
                    }
                }
            }

            if let group = message.infoGroup {
                FableInfoGroupCard(group: group)
            }

            if let flow = message.flowDiagram {
                FableFlowDiagramCard(diagram: flow)
            }

            if let chart = message.chartData {
                FableChartCard(chart: chart)
            }

            if let doc = message.documentData {
                FableDocumentCard(document: doc) { pdfURL in
                    router.presentShare(url: pdfURL)
                }
            }

            if let card = message.interactiveCard {
                interactiveCardView(card, message: message)
            }

            if !message.sources.isEmpty {
                FableSourcesRow(sources: message.sources)
            }

            if !message.followUps.isEmpty && message.status == .completed {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(message.followUps, id: \.self) { suggestion in
                            Button {
                                viewModel.draftText = suggestion
                                viewModel.sendDraft()
                            } label: {
                                Text(suggestion)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .fableGlassCapsule()
                            }
                            .buttonStyle(FablePressStyle())
                        }
                    }
                }
            }

            if message.status == .completed && !message.content.isEmpty {
                HStack(spacing: 20) {
                    Button {
                        FableHaptics.success()
                        viewModel.copyMessage(message)
                        copiedMessageId = message.id
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            if copiedMessageId == message.id { copiedMessageId = nil }
                        }
                    } label: {
                        Image(systemName: copiedMessageId == message.id ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(copiedMessageId == message.id ? .green : .secondary)
                    }
                    .accessibilityLabel("Copy response")

                    Button {
                        viewModel.setFeedback(.up, for: message)
                    } label: {
                        Image(systemName: message.feedback == .up ? "hand.thumbsup.fill" : "hand.thumbsup")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(message.feedback == .up ? FablePalette.blue : .secondary)
                    }
                    .accessibilityLabel("Good response")

                    Button {
                        viewModel.setFeedback(.down, for: message)
                    } label: {
                        Image(systemName: message.feedback == .down ? "hand.thumbsdown.fill" : "hand.thumbsdown")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(message.feedback == .down ? .red : .secondary)
                    }
                    .accessibilityLabel("Bad response")

                    Button {
                        voiceService.toggleSpeak(message.content)
                    } label: {
                        Image(systemName: voiceService.isSpeaking ? "speaker.slash.fill" : "speaker.wave.2")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(voiceService.isSpeaking ? FablePalette.blue : .secondary)
                    }
                    .accessibilityLabel(voiceService.isSpeaking ? "Stop reading aloud" : "Read aloud")

                    Button {
                        router.presentShare(text: message.content)
                    } label: {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .accessibilityLabel("Share response")

                    Menu {
                        Button {
                            viewModel.retryMessage(message)
                        } label: {
                            Label("Regenerate", systemImage: "arrow.clockwise")
                        }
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
                        Button(role: .destructive) {
                            viewModel.deleteMessage(message)
                        } label: {
                            Label("Delete", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .rotationEffect(.degrees(90))
                            .font(.system(size: 15, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                    .accessibilityLabel("More response actions")
                }
                .padding(.top, 4)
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
                .padding(.top, 2)
            }
        }
        .padding(.trailing, 12)
    }

    private func interactiveCardView(_ card: InteractiveChoiceCard, message: ChatMessage) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(card.prompt)
                .font(.system(size: 16, weight: .semibold))

            ForEach(card.options, id: \.self) { option in
                let currentPick = card.isSubmitted ? card.selectedOption : pendingQuizSelections[message.id]
                let isSelected = currentPick == option
                Button {
                    guard !card.isSubmitted else { return }
                    withAnimation(FableMotion.snappyBouncy) {
                        pendingQuizSelections[message.id] = option
                    }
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
                        isSelected ? FablePalette.blue.opacity(0.14) : Color.primary.opacity(0.06),
                        in: Capsule()
                    )
                }
                .buttonStyle(FablePressStyle())
                .disabled(card.isSubmitted)
            }

            if !card.isSubmitted {
                Button {
                    if let choice = pendingQuizSelections[message.id] {
                        viewModel.submitInteractiveChoice(
                            messageId: message.id,
                            conversationId: message.conversationId,
                            option: choice
                        )
                    }
                } label: {
                    Text("Submit")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .fablePrimaryPill()
                }
                .buttonStyle(FablePressStyle())
                .disabled(pendingQuizSelections[message.id] == nil)
                .opacity(pendingQuizSelections[message.id] == nil ? 0.5 : 1.0)
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private func attachmentsGrid(_ attachments: [AttachmentItem]) -> some View {
        HStack(spacing: 8) {
            Spacer(minLength: 48)
            ForEach(attachments) { att in
                if att.kind == .image,
                   let thumb = ImageProcessor.thumbnail(at: viewModel.fileURL(for: att), maxPixelSize: 320) {
                    Button {
                        if let full = UIImage(contentsOfFile: viewModel.fileURL(for: att).path) {
                            fullScreenImage = full
                        } else {
                            fullScreenImage = thumb
                        }
                    } label: {
                        Image(uiImage: thumb)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 96, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(Color.white.opacity(0.45), lineWidth: 0.9)
                            )
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("View image \(att.fileName) full screen")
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
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .fableGlassCapsule()
                }
            }
        }
    }

    @ViewBuilder
    private func messageContextMenu(_ message: ChatMessage) -> some View {
        Button {
            FableHaptics.light()
            viewModel.copyMessage(message)
        } label: {
            Label("Copy", systemImage: "doc.on.doc")
        }

        if message.role == .user {
            Button {
                FableHaptics.light()
                viewModel.editAndResendMessage(message)
            } label: {
                Label("Edit & Resend", systemImage: "pencil")
            }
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
