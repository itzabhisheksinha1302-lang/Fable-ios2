import SwiftUI
import UIKit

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
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 64)
                    .padding(.bottom, 18)
                }
                .onChange(of: viewModel.currentConversationMessages.count) { newCount in
                    guard newCount > 0 else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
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

            if message.status.isInFlight && message.activeVerb == "Sketching it out" {
                FableImageSketchLoaderView()
            }

            if let webURLs = message.webImageURLs, !webURLs.isEmpty {
                FableWebImagesCollageView(urls: webURLs)
            }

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
                FableQuizCardView(card: card) {
                    viewModel.draftText = "Quiz me again with new questions on this topic"
                    viewModel.sendDraft()
                }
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
                        FableShareNodesIcon()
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

/// Playable Snake mini-game on a 10x10 dotted matrix while generating images ("Sketching it out").
private struct FableImageSketchLoaderView: View {
    private enum Direction { case up, down, left, right }

    @State private var snake: [(Int, Int)] = [(5, 5), (5, 4), (5, 3), (5, 2), (5, 1)]
    @State private var food: (Int, Int) = (2, 1)
    @State private var dir: Direction = .right
    @State private var score: Int = 0
    private let gridSize = 10
    private let timer = Timer.publish(every: 0.24, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 12) {
                ForEach(0..<gridSize, id: \.self) { r in
                    HStack(spacing: 12) {
                        ForEach(0..<gridSize, id: \.self) { c in
                            let isHead = snake.first?.0 == r && snake.first?.1 == c
                            let isBody = snake.dropFirst().contains(where: { $0.0 == r && $0.1 == c })
                            let isFood = food.0 == r && food.1 == c

                            ZStack {
                                if isHead {
                                    Circle()
                                        .fill(FablePalette.blue)
                                        .frame(width: 13, height: 13)
                                        .overlay(
                                            HStack(spacing: 2) {
                                                Circle().fill(.white).frame(width: 2.2, height: 2.2)
                                                Circle().fill(.white).frame(width: 2.2, height: 2.2)
                                            }
                                        )
                                } else if isBody {
                                    Circle()
                                        .fill(FablePalette.blue.opacity(0.92))
                                        .frame(width: 11, height: 11)
                                } else if isFood {
                                    Circle()
                                        .fill(FablePalette.blue)
                                        .frame(width: 12, height: 12)
                                } else {
                                    Circle()
                                        .fill(Color.secondary.opacity(0.22))
                                        .frame(width: 3.5, height: 3.5)
                                }
                            }
                            .frame(width: 13, height: 13)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .gesture(
                DragGesture(minimumDistance: 16)
                    .onEnded { val in
                        if abs(val.translation.width) > abs(val.translation.height) {
                            if val.translation.width > 0 && dir != .left { dir = .right }
                            else if val.translation.width < 0 && dir != .right { dir = .left }
                        } else {
                            if val.translation.height > 0 && dir != .up { dir = .down }
                            else if val.translation.height < 0 && dir != .down { dir = .up }
                        }
                    }
            )

            Text("Swipe to play · Score \(score)")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.secondary)
                .padding(.leading, 4)
        }
        .onReceive(timer) { _ in
            stepSnake()
        }
    }

    private func stepSnake() {
        guard let head = snake.first else { return }
        var next = head
        switch dir {
        case .up: next.0 = (head.0 - 1 + gridSize) % gridSize
        case .down: next.0 = (head.0 + 1) % gridSize
        case .left: next.1 = (head.1 - 1 + gridSize) % gridSize
        case .right: next.1 = (head.1 + 1) % gridSize
        }
        snake.insert(next, at: 0)
        if next.0 == food.0 && next.1 == food.1 {
            score += 1
            food = (Int.random(in: 0..<gridSize), Int.random(in: 0..<gridSize))
        } else {
            snake.removeLast()
        }
    }
}

/// Renders web research images as a 3-photo bento collage or 2-up strip matching Screenshot_20261206-183428.jpg.
private struct FableWebImagesCollageView: View {
    let urls: [String]

    var body: some View {
        if urls.count >= 3 {
            HStack(spacing: 4) {
                webTile(urls[0], width: 165, height: 150)
                VStack(spacing: 4) {
                    webTile(urls[1], width: 110, height: 73)
                    webTile(urls[2], width: 110, height: 73)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            HStack(spacing: 6) {
                ForEach(urls.prefix(2), id: \.self) { u in
                    webTile(u, width: 140, height: 105)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
    }

    private func webTile(_ raw: String, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if let url = URL(string: raw) {
                AsyncImage(url: url) { phase in
                    if case .success(let image) = phase {
                        image.resizable().scaledToFill()
                    } else {
                        Color.primary.opacity(0.06)
                    }
                }
            } else {
                Color.primary.opacity(0.06)
            }
        }
        .frame(width: width, height: height)
        .clipped()
    }
}

/// Interactive multi-question Quiz Card matching Screenshot_20261206-184434.jpg..184537.jpg.
private struct FableQuizCardView: View {
    let card: InteractiveChoiceCard
    let onNextQuiz: () -> Void

    @State private var currentIndex: Int = 0
    @State private var selectedByQuestion: [Int: Int] = [:]
    @State private var showHint: Bool = false
    @State private var showSummary: Bool = false

    private var questions: [QuizQuestionItem] { card.normalizedQuestions }
    private var letters: [String] { ["A", "B", "C", "D", "E", "F"] }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if showSummary {
                summaryView
            } else if currentIndex < questions.count {
                questionView(questions[currentIndex])
            }
        }
        .padding(18)
        .fableGlass(radius: 26)
    }

    private func questionView(_ q: QuizQuestionItem) -> some View {
        let picked = selectedByQuestion[currentIndex]
        let isAnswered = picked != nil

        return VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                Button {
                    if currentIndex > 0 {
                        withAnimation(FableMotion.bouncy) { currentIndex -= 1; showHint = false }
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(currentIndex > 0 ? .primary : .secondary.opacity(0.4))
                }
                .disabled(currentIndex == 0)

                if questions.count > 1 {
                    Text("\(currentIndex + 1) of \(questions.count)")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(.secondary)
                }

                Button {
                    if currentIndex + 1 < questions.count {
                        withAnimation(FableMotion.bouncy) { currentIndex += 1; showHint = false }
                    }
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(currentIndex + 1 < questions.count ? .primary : .secondary.opacity(0.4))
                }
                .disabled(currentIndex + 1 >= questions.count)

                Spacer()

                if let hint = q.hint, !hint.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { showHint.toggle() }
                    } label: {
                        Image(systemName: showHint ? "lightbulb.fill" : "lightbulb")
                            .font(.system(size: 15))
                            .foregroundColor(showHint ? .orange : .primary)
                    }
                }

                Button {
                    UIPasteboard.general.string = q.prompt
                    FableHaptics.light()
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
            }

            Text(q.prompt)
                .font(.system(size: 16.5, weight: .medium))
                .foregroundColor(.primary)
                .fixedSize(horizontal: false, vertical: true)

            if showHint, let hint = q.hint, !hint.isEmpty {
                Text(hint)
                    .font(.system(size: 13))
                    .foregroundColor(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(q.options.enumerated()), id: \.offset) { idx, option in
                    let isPicked = picked == idx
                    let isCorrectOption = q.correctIndex == idx
                    let showAsGreen = isAnswered && (isCorrectOption || (q.correctIndex == nil && isPicked))
                    let showAsRed = isAnswered && isPicked && q.correctIndex != nil && !isCorrectOption

                    Button {
                        guard !isAnswered else { return }
                        FableHaptics.light()
                        withAnimation(FableMotion.bouncy) { selectedByQuestion[currentIndex] = idx }
                    } label: {
                        HStack(alignment: .top, spacing: 12) {
                            let badgeColor: Color = showAsGreen ? .green : (showAsRed ? .red : .secondary.opacity(0.35))
                            ZStack {
                                if showAsGreen || showAsRed {
                                    Circle().fill(badgeColor).frame(width: 28, height: 28)
                                    Text(idx < letters.count ? letters[idx] : "\(idx + 1)")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(.white)
                                } else {
                                    Circle().stroke(badgeColor, lineWidth: 1.2).frame(width: 28, height: 28)
                                    Text(idx < letters.count ? letters[idx] : "\(idx + 1)")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.primary)
                                }
                            }

                            VStack(alignment: .leading, spacing: 4) {
                                Text(option)
                                    .font(.system(size: 15.5, weight: (isPicked || showAsGreen) ? .medium : .regular))
                                    .foregroundColor(isAnswered && !isPicked && !showAsGreen ? .secondary : .primary)
                                    .multilineTextAlignment(.leading)

                                if (showAsGreen || showAsRed), let exp = q.explanation, !exp.isEmpty {
                                    Text(exp)
                                        .font(.system(size: 13))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isAnswered)
                }
            }

            HStack {
                Spacer()
                Button {
                    FableHaptics.light()
                    withAnimation(FableMotion.bouncy) {
                        if currentIndex + 1 < questions.count {
                            currentIndex += 1
                            showHint = false
                        } else {
                            showSummary = true
                        }
                    }
                } label: {
                    Text(currentIndex + 1 < questions.count ? "Next" : "Results")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(isAnswered ? .primary : .secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Capsule().stroke(Color.primary.opacity(isAnswered ? 0.25 : 0.12), lineWidth: 1))
                }
                .disabled(!isAnswered)
            }
        }
    }

    private var summaryView: some View {
        let correctCount = questions.enumerated().filter { idx, q in
            guard let picked = selectedByQuestion[idx] else { return false }
            return q.correctIndex == nil || q.correctIndex == picked
        }.count

        return VStack(alignment: .leading, spacing: 14) {
            Text(card.title ?? "Quiz Results")
                .font(.system(size: 13.5, weight: .medium))
                .foregroundColor(.secondary)

            Text("Nice work — you got \(correctCount) out of \(questions.count) correct.")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(Array(questions.enumerated()), id: \.offset) { idx, q in
                    let picked = selectedByQuestion[idx]
                    let isRight = picked != nil && (q.correctIndex == nil || q.correctIndex == picked)
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: isRight ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .font(.system(size: 20))
                            .foregroundColor(isRight ? .green : .red)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(q.prompt)
                                .font(.system(size: 14.5, weight: .medium))
                                .foregroundColor(.primary)
                            if let exp = q.explanation, !exp.isEmpty {
                                Text(exp)
                                    .font(.system(size: 12.5))
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                }
            }

            HStack(spacing: 12) {
                Button {
                    FableHaptics.light()
                    withAnimation(FableMotion.bouncy) {
                        selectedByQuestion = [:]
                        currentIndex = 0
                        showHint = false
                        showSummary = false
                    }
                } label: {
                    Text("Try again")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Capsule().stroke(Color.primary.opacity(0.18), lineWidth: 1))
                }

                Button {
                    FableHaptics.light()
                    onNextQuiz()
                } label: {
                    Text("Next quiz")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(Color.primary, in: Capsule())
                }
            }
            .padding(.top, 4)
        }
    }
}
