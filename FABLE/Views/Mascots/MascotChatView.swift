import SwiftUI

/// Dedicated Mascot Chat screen matching IMG_4e363362-9ed1-4836-9a63-482b7003333d.jpg:
/// Centered mascot avatar + name at top, grey left bubbles, sky-blue right bubbles,
/// and an animated blank-page mascot stage cycling through verbs (Playing, Dancing, Singing,
/// Staring, Crying, Drawing, etc.).
struct MascotChatView: View {
    let mascot: FableMascotProfile

    @EnvironmentObject private var mascotStore: MascotChatStore
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var router: AppRouter

    @State private var draft = ""
    @State private var currentVerb: MascotVerb = MascotVerb.allCases.randomElement() ?? .playing
    @FocusState private var inputFocused: Bool

    private var messages: [MascotMessage] {
        mascotStore.messages(for: mascot.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: circular < | centered Mascot Avatar + Name | spacer
            HStack {
                Button {
                    router.navigate(to: .mascots)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())

                Spacer()

                VStack(spacing: 2) {
                    Circle()
                        .fill(mascot.backdropColor)
                        .frame(width: 32, height: 32)
                        .overlay(MascotCharacterView(mascot: mascot, size: 28, animated: false))
                    Text(mascot.name)
                        .font(.system(size: 13, weight: .semibold))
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
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Let \(mascot.name) message first")
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 8)

            if messages.isEmpty {
                animatedBlankStage
            } else {
                ScrollViewReader { proxy in
                    ScrollView(showsIndicators: false) {
                        LazyVStack(spacing: 10) {
                            ForEach(messages) { msg in
                                bubbleRow(msg)
                                    .id(msg.id)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 16)
                    }
                    .onChange(of: messages.count) { _ in
                        if let last = messages.last {
                            withAnimation(FableMotion.bouncy) {
                                proxy.scrollTo(last.id, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack(spacing: 8) {
                TextField("Message \(mascot.name)...", text: $draft)
                    .font(.system(size: 15))
                    .focused($inputFocused)
                    .submitLabel(.send)
                    .onSubmit(send)

                Button(action: send) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 32, height: 32)
                        .background(
                            draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.secondary.opacity(0.4) : FablePalette.blue,
                            in: Circle()
                        )
                }
                .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .fableGlassCapsule()
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
        .onAppear {
            mascotStore.markRead(mascot.id)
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

    private func bubbleRow(_ msg: MascotMessage) -> some View {
        HStack {
            if msg.isUser { Spacer(minLength: 56) }

            Text(msg.text)
                .font(.system(size: 15))
                .foregroundColor(msg.isUser ? .primary : .primary)
                .padding(.horizontal, 15)
                .padding(.vertical, 10)
                .background(
                    msg.isUser
                        ? Color(red: 0.78, green: 0.90, blue: 1.00).opacity(0.65)
                        : Color.primary.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )

            if !msg.isUser { Spacer(minLength: 56) }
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
