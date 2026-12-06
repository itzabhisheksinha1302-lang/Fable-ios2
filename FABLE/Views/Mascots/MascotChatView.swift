import SwiftUI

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

    @State private var draft = ""
    @State private var currentVerb: MascotVerb = MascotVerb.allCases.randomElement() ?? .playing
    @State private var typingPulse = false
    @State private var showingPlusMenu = false
    @FocusState private var inputFocused: Bool

    private var messages: [MascotMessage] {
        mascotStore.messages(for: mascot.id)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()

            if messages.isEmpty {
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
        .onAppear {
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

            // iOS 27 Messages style: overlapping circular avatar + Liquid Glass name capsule
            VStack(spacing: -8) {
                Circle()
                    .fill(mascot.backdropColor)
                    .frame(width: 44, height: 44)
                    .overlay(MascotCharacterView(mascot: mascot, size: 38, animated: false))
                    .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 2))
                    .zIndex(2)

                HStack(spacing: 4) {
                    Text(mascot.name)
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

            Spacer()

            Button {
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
                    .frame(width: 40, height: 40)
                    .fableGlassCircle()
            }
            .buttonStyle(FablePressStyle())
            .accessibilityLabel("Let \(mascot.name) message first")
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var mascotPlusPopover: some View {
        VStack(alignment: .leading, spacing: 2) {
            plusMenuRow(icon: "sparkles", color: .purple, title: "Message First") {
                showingPlusMenu = false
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

            plusMenuRow(icon: "paintbrush.fill", color: FablePalette.blue, title: "Draw Together") {
                showingPlusMenu = false
                draft = "Let's draw or brainstorm something fun together!"
                send()
            }

            plusMenuRow(icon: "brain.head.profile", color: .green, title: "Private Memory") {
                showingPlusMenu = false
                draft = "What do you remember about our chats?"
                send()
            }
        }
        .padding(8)
        .frame(width: 215)
        .fableGlassSurface(cornerRadius: 22)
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

            MascotCharacterView(mascot: mascot, verb: currentVerb, size: 120, animated: true)

            Text("\(mascot.name) is \(currentVerb.rawValue.lowercased())")
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)

            Text(mascot.tagline)
                .font(.system(size: 13))
                .foregroundColor(.secondary)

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

                if !msg.isUser { Spacer(minLength: 56) }
            }

            if msg.isUser && isLastUser {
                Text("Delivered")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.trailing, 4)
            }
        }
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        FableHaptics.light()
        draft = ""
        inputFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        mascotStore.sendMessage(
            text,
            to: mascot,
            aiService: container.aiClient,
            settingsStore: container.settingsStore
        )
    }
}
