import SwiftUI
import UIKit

/// Dedicated Mascot Chat screen combining the iOS 27 Messages Liquid Glass UI
/// (Screenshot_20261206-161553.jpg) with animated Mascot blank-page verbs:
/// - Floating Liquid Glass top bar: `<` circle | Avatar + `Name >` glass pill | Sparkle circle
/// - Crisp iMessage-blue right user bubbles + soft gray left mascot bubbles + 3-dot typing pill
/// - Two-piece bottom bar: circular `+` Liquid Glass button (opens floating glass menu) + `Message` capsule
struct MascotChatView: View {
    let mascot: FableMascotProfile

    @EnvironmentObject private var mascotStore: MascotChatStore
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter
    @Environment(\.openURL) private var openURL

    @State private var draft = ""
    @State private var currentVerb: MascotVerb = MascotVerb.allCases.randomElement() ?? .playing
    @State private var typingPulse = false
    @State private var showingPlusMenu = false
    @State private var pipBrowserURL: URL?
    @State private var showingStage = true
    @State private var showingAbout = false
    @State private var showingCall = false
    @FocusState private var inputFocused: Bool

    private var messages: [MascotMessage] {
        mascotStore.messages(for: mascot.id)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()

            if showingStage {
                animatedBlankStage
                    .padding(.top, 78)
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            Color.clear.frame(height: 82)

                            ForEach(messages) { msg in
                                bubbleRow(msg, isLastUser: msg.id == messages.last(where: { $0.isUser })?.id)
                                    .id(msg.id)
                            }

                            if mascotStore.isSending {
                                typingIndicatorRow
                                    .id("typing-indicator")
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                    }
                    .onTapGesture {
                        if showingPlusMenu {
                            withAnimation(FableMotion.bouncy) { showingPlusMenu = false }
                        }
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last {
                            withAnimation(FableMotion.bouncy) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                    .onChange(of: mascotStore.isSending) { sending in
                        if sending {
                            withAnimation(FableMotion.bouncy) {
                                proxy.scrollTo("typing-indicator", anchor: .bottom)
                            }
                        }
                    }
                }
            }

            // Floating iOS 27 Liquid Glass top bar with background fading underneath
            mascotTopBar
                .background(
                    LinearGradient(
                        colors: [
                            Color(uiColor: .systemBackground).opacity(0.95),
                            Color(uiColor: .systemBackground).opacity(0.65),
                            Color(uiColor: .systemBackground).opacity(0.0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .ignoresSafeArea(edges: .top)
                )

            if let pipURL = pipBrowserURL {
                HStack {
                    Spacer()
                    TaskBrowserPiPView(
                        url: pipURL,
                        isActive: mascotStore.isSending,
                        onClose: {
                            withAnimation(FableMotion.bouncy) { pipBrowserURL = nil }
                        }
                    )
                }
                .padding(.top, 84)
                .padding(.trailing, 14)
                .zIndex(7)
            }

            // Floating `+` popover menu matching iOS 27 Messages screenshot
            if showingPlusMenu {
                Color.black.opacity(0.08)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(FableMotion.bouncy) { showingPlusMenu = false }
                    }
                    .zIndex(8)

                VStack {
                    Spacer()
                    HStack {
                        mascotPlusPopover
                            .padding(.leading, 16)
                            .padding(.bottom, 68)
                        Spacer()
                    }
                }
                .transition(.scale(scale: 0.90, anchor: .bottomLeading).combined(with: .opacity))
                .zIndex(9)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    FableHaptics.light()
                    withAnimation(FableMotion.bouncy) {
                        showingPlusMenu.toggle()
                    }
                } label: {
                    Image(systemName: showingPlusMenu ? "xmark" : "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 40, height: 40)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Mascot actions")

                HStack(spacing: 8) {
                    TextField("Message", text: $draft)
                        .font(.system(size: 15))
                        .focused($inputFocused)
                        .submitLabel(.send)
                        .onSubmit(send)

                    Button(action: send) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 30, height: 30)
                            .background(
                                draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.secondary.opacity(0.35) : FablePalette.blue,
                                in: Circle()
                            )
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .fableGlassCapsule()
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .sheet(isPresented: $showingAbout) {
            MascotAboutView(
                mascot: mascot,
                onStartCall: { showingCall = true },
                onStartConference: { showingCall = true }
            )
            .environmentObject(mascotStore)
        }
        .fullScreenCover(isPresented: $showingCall) {
            MascotCallView(initialMascots: [mascot])
                .environmentObject(container)
                .environmentObject(mascotStore)
        }
        .onAppear {
            showingStage = true
            currentVerb = MascotVerb.allCases.randomElement() ?? .dancing
            mascotStore.markRead(mascot.id)
        }
    }

    private var mascotTopBar: some View {
        HStack(alignment: .top) {
            Button {
                router.navigate(to: .mascots)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .fableGlassCircle()
            }
            .buttonStyle(FablePressStyle())

            Spacer()

            // iOS 27 Messages style: overlapping circular avatar + Liquid Glass name capsule (tap for About)
            Button {
                FableHaptics.light()
                showingAbout = true
            } label: {
                VStack(spacing: -8) {
                    Circle()
                        .fill(mascot.backdropColor)
                        .frame(width: 44, height: 44)
                        .overlay(MascotCharacterView(mascot: mascot, size: 38, animated: false))
                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                        .zIndex(2)

                    HStack(spacing: 4) {
                        Text(mascotStore.customization(for: mascot).nickname)
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundColor(.primary)

                        if mascotStore.isSending {
                            Text("· \(currentVerb.rawValue)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        } else {
                            Image(systemName: "chevron.right")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 10)
                    .padding(.bottom, 5)
                    .fableGlassCapsule()
                    .zIndex(1)
                }
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 8) {
                Button {
                    FableHaptics.light()
                    showingCall = true
                } label: {
                    Image(systemName: "phone.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Call \(mascot.name)")

                Button {
                    withAnimation(FableMotion.bouncy) { showingStage = false }
                    Task {
                        await mascotStore.triggerProactiveMessage(
                            for: mascot,
                            aiService: container.aiClient,
                            settingsStore: container.settingsStore
                        )
                    }
                } label: {
                    Image(systemName: "sparkles")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Let \(mascot.name) message first")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var mascotPlusPopover: some View {
        VStack(alignment: .leading, spacing: 2) {
            plusMenuRow(icon: "sparkles", color: .purple, title: "Message First") {
                showingPlusMenu = false
                withAnimation(FableMotion.bouncy) { showingStage = false }
                Task {
                    await mascotStore.triggerProactiveMessage(
                        for: mascot,
                        aiService: container.aiClient,
                        settingsStore: container.settingsStore
                    )
                }
            }

            plusMenuRow(icon: "scribble.variable", color: .orange, title: "Switch Activity") {
                showingPlusMenu = false
                withAnimation(FableMotion.bouncy) {
                    currentVerb = MascotVerb.allCases.randomElement() ?? .drawing
                }
            }

            plusMenuRow(icon: "briefcase.fill", color: .indigo, title: "Find Clients & Leads") {
                showingPlusMenu = false
                draft = "Search live for client opportunities and leads for my work!"
                send()
            }

            plusMenuRow(icon: "photo.fill", color: FablePalette.blue, title: "Generate Image") {
                showingPlusMenu = false
                draft = "Generate a crisp, creative image for my project"
                send()
            }

            plusMenuRow(icon: "film.fill", color: .pink, title: "Video Storyboard") {
                showingPlusMenu = false
                draft = "Create a short promo video storyboard & script"
                send()
            }

            plusMenuRow(icon: "checkmark.shield.fill", color: FablePalette.blue, title: "Approval Card") {
                showingPlusMenu = false
                withAnimation(FableMotion.bouncy) { showingStage = false }
                mascotStore.appendDemoMuseCard(for: mascot, kind: .approval)
            }

            plusMenuRow(icon: "doc.richtext.fill", color: .red, title: "Document / PDF") {
                showingPlusMenu = false
                withAnimation(FableMotion.bouncy) { showingStage = false }
                mascotStore.appendDemoMuseCard(for: mascot, kind: .document)
            }

            plusMenuRow(icon: "safari.fill", color: .teal, title: "Live Browser") {
                showingPlusMenu = false
                withAnimation(FableMotion.bouncy) { showingStage = false }
                mascotStore.appendDemoMuseCard(for: mascot, kind: .browser)
            }

            plusMenuRow(icon: "brain.head.profile", color: .green, title: "Private Memory") {
                showingPlusMenu = false
                draft = "What do you remember about our chats?"
                send()
            }
        }
        .padding(8)
        .frame(width: 215)
        .fableGlass(radius: 22)
    }

    private func plusMenuRow(icon: String, color: Color, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Circle()
                    .fill(color.opacity(0.16))
                    .frame(width: 30, height: 30)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(color)
                    )

                Text(title)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.primary)

                Spacer()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var typingIndicatorRow: some View {
        HStack {
            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.secondary.opacity(0.65))
                        .frame(width: 6, height: 6)
                        .scaleEffect(typingPulse ? 1.0 : 0.65)
                        .animation(
                            .easeInOut(duration: 0.55)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.16),
                            value: typingPulse
                        )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .background(
                Color(uiColor: .secondarySystemBackground),
                in: Capsule()
            )
            .onAppear { typingPulse = true }
            .onDisappear { typingPulse = false }

            Spacer(minLength: 56)
        }
    }

    private var animatedBlankStage: some View {
        VStack(spacing: 16) {
            Spacer()

            MascotCharacterView(mascot: mascot, verb: currentVerb, size: 190, animated: true)

            Text("\(mascot.name) is \(currentVerb.rawValue.lowercased())")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)

            Text(mascot.tagline)
                .font(.system(size: 13))
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                Button {
                    withAnimation(FableMotion.bouncy) {
                        currentVerb = MascotVerb.allCases.randomElement() ?? .dancing
                    }
                } label: {
                    Text("Switch activity")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(FablePalette.blue)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())

                if !messages.isEmpty {
                    Button {
                        withAnimation(FableMotion.bouncy) {
                            showingStage = false
                        }
                    } label: {
                        Text("History (\(messages.count))")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .fableGlassCapsule()
                    }
                    .buttonStyle(FablePressStyle())
                }
            }

            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            Timer.scheduledTimer(withTimeInterval: 5.5, repeats: true) { _ in
                withAnimation(FableMotion.bouncy) {
                    currentVerb = MascotVerb.allCases.randomElement() ?? .playing
                }
            }
        }
    }

    private func bubbleRow(_ msg: MascotMessage, isLastUser: Bool) -> some View {
        VStack(alignment: msg.isUser ? .trailing : .leading, spacing: 3) {
            HStack {
                if msg.isUser { Spacer(minLength: 56) }

                Text(msg.text)
                    .font(.system(size: 15))
                    .foregroundColor(msg.isUser ? .white : .primary)
                    .padding(.horizontal, 15)
                    .padding(.vertical, 10)
                    .background(
                        msg.isUser
                            ? FablePalette.blue
                            : Color(uiColor: .secondarySystemBackground),
                        in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                    )

                if !msg.isUser {
                    Button {
                        FableHaptics.light()
                        container.voiceService.speakHuman(
                            msg.text,
                            geminiAPIKey: container.settingsStore.resolvedHumanVoiceKey,
                            voiceProfile: mascot.voiceProfile
                        )
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.secondary)
                            .frame(width: 26, height: 26)
                            .background(Color.primary.opacity(0.05), in: Circle())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 32)
                }
            }

            if let fileName = msg.generatedImageFileName, !msg.isUser {
                let fileURL = mascotStore.mascotImageURL(fileName: fileName)
                if let uiImage = UIImage(contentsOfFile: fileURL.path) {
                    Image(uiImage: uiImage)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: 260, maxHeight: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .onTapGesture {
                            router.presentShare(url: fileURL)
                        }
                }
            }

            if let card = msg.actionCard, !msg.isUser {
                museActionCardView(card, messageId: msg.id)
            }

            if msg.isUser && isLastUser {
                Text("Delivered")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.trailing, 4)
            }
        }
    }

    @ViewBuilder
    private func museActionCardView(_ card: MascotActionCard, messageId: UUID) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            switch card.kind {
            case .approval:
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.primary)
                    Text(card.title)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.primary)
                }

                if !card.subtitle.isEmpty {
                    Text(card.subtitle)
                        .font(.system(size: 12.5))
                        .foregroundColor(.secondary)
                }

                if let decision = card.decision {
                    Text(decision == "allowed" ? "Allowed" : "Denied")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(decision == "allowed" ? .green : .secondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.primary.opacity(0.06), in: Capsule())
                } else {
                    HStack(spacing: 10) {
                        Button {
                            FableHaptics.light()
                            withAnimation(FableMotion.bouncy) {
                                mascotStore.resolveActionCard(messageId: messageId, for: mascot, allowed: false)
                            }
                        } label: {
                            Text("Deny")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.primary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(Color.primary.opacity(0.08), in: Capsule())
                        }
                        .buttonStyle(FablePressStyle())

                        Button {
                            FableHaptics.success()
                            withAnimation(FableMotion.bouncy) {
                                mascotStore.resolveActionCard(messageId: messageId, for: mascot, allowed: true)
                            }
                        } label: {
                            Text("Allow")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 38)
                                .background(FablePalette.blue, in: Capsule())
                        }
                        .buttonStyle(FablePressStyle())
                    }
                }

            case .document:
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color.red)
                        .frame(width: 30, height: 34)
                        .overlay(
                            Text("PDF")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundColor(.white)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.primary)
                        if !card.subtitle.isEmpty {
                            Text(card.subtitle)
                                .font(.system(size: 11.5))
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                        }
                    }
                    Spacer()
                    Button {
                        if let pdfURL = exportMascotPDF(title: card.title, body: card.subtitle) {
                            router.presentShare(url: pdfURL)
                        }
                    } label: {
                        Text("Open")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(FablePalette.blue, in: Capsule())
                    }
                    .buttonStyle(FablePressStyle())
                }

            case .video:
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(
                            LinearGradient(colors: [.pink, .purple], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                        .frame(width: 36, height: 36)
                        .overlay(
                            Image(systemName: "play.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                        )
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.title)
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.primary)
                        if !card.subtitle.isEmpty {
                            Text(card.subtitle)
                                .font(.system(size: 11.5))
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }

            case .browser:
                HStack(spacing: 8) {
                    Image(systemName: "globe")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(FablePalette.blue)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(card.title)
                            .font(.system(size: 13.5, weight: .semibold))
                        if !card.subtitle.isEmpty {
                            Text(card.subtitle)
                                .font(.system(size: 11.5))
                                .foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                }

                if let raw = card.urlString, let url = URL(string: raw) {
                    Button {
                        withAnimation(FableMotion.bouncy) {
                            pipBrowserURL = url
                        }
                    } label: {
                        Text("Open browser")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(maxWidth: .infinity)
                            .frame(height: 36)
                            .background(Color.primary.opacity(0.08), in: Capsule())
                    }
                    .buttonStyle(FablePressStyle())
                }
            }
        }
        .padding(14)
        .frame(maxWidth: 280, alignment: .leading)
        .fableGlass(radius: 20)
        .padding(.trailing, 44)
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        FableHaptics.light()
        draft = ""
        inputFocused = false
        withAnimation(FableMotion.bouncy) {
            showingStage = false
        }
        mascotStore.sendMessage(
            text,
            to: mascot,
            aiService: container.aiClient,
            settingsStore: container.settingsStore
        )
    }

    private func exportMascotPDF(title: String, body: String) -> URL? {
        let safe = title.replacingOccurrences(of: "/", with: "-").trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = safe.hasSuffix(".pdf") ? safe : "\(safe.isEmpty ? "Mascot_Brief" : safe).pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        let bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        let data = UIGraphicsPDFRenderer(bounds: bounds).pdfData { ctx in
            ctx.beginPage()
            let tAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 22, weight: .bold), .foregroundColor: UIColor.black]
            let bAttrs: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: 13.5, weight: .regular), .foregroundColor: UIColor.darkGray]
            title.draw(in: CGRect(x: 48, y: 48, width: 516, height: 40), withAttributes: tAttrs)
            body.draw(in: CGRect(x: 48, y: 100, width: 516, height: 644), withAttributes: bAttrs)
        }
        try? data.write(to: url, options: [.atomic])
        return url
    }
}
