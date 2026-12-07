import SwiftUI

/// Live two-way Voice Talk mode matching Screenshot_20261206-185419.jpg:
/// Glowing sky-blue/white orb in center, `+ Ask Fable` capsule, mic mute/unmute circle, and `X` close button.
struct VoiceTalkView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var voiceService: VoiceInputService
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var container: AppContainer

    @State private var orbScale: CGFloat = 1.0
    @State private var isMuted: Bool = false
    @State private var liveTranscript: String = ""
    @State private var assistantReplyText: String = ""
    @State private var isThinking: Bool = false
    @State private var quickAskText: String = ""
    @State private var showingTextInput: Bool = false

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // Top bar: menu/back circle | spacer | settings sliders circle
                HStack {
                    Button {
                        stopAllAudio()
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.down")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 42, height: 42)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())

                    Spacer()

                    Button {
                        stopAllAudio()
                        dismiss()
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 42, height: 42)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Spacer()

                // Center Sky-Blue / White Voice Orb
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.24, green: 0.56, blue: 0.98),
                                    Color(red: 0.62, green: 0.82, blue: 1.00),
                                    Color.white.opacity(0.95)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 210, height: 210)
                        .scaleEffect(orbScale)
                        .shadow(color: Color(red: 0.24, green: 0.56, blue: 0.98).opacity(0.28), radius: 26, x: 0, y: 10)
                }
                .onTapGesture {
                    toggleListening()
                }

                VStack(spacing: 6) {
                    Text(statusLabel)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.primary)
                        .padding(.top, 24)

                    if !liveTranscript.isEmpty {
                        Text(liveTranscript)
                            .font(.system(size: 13.5))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .padding(.horizontal, 32)
                    } else if !assistantReplyText.isEmpty {
                        Text(assistantReplyText)
                            .font(.system(size: 13.5))
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(3)
                            .padding(.horizontal, 32)
                    }
                }

                Spacer()

                // Bottom bar: + Ask Fable | mic toggle | X close
                HStack(spacing: 10) {
                    if showingTextInput {
                        HStack(spacing: 8) {
                            TextField("Ask Fable...", text: $quickAskText)
                                .font(.system(size: 15))
                                .submitLabel(.send)
                                .onSubmit { sendVoicePrompt(quickAskText); quickAskText = "" }

                            Button {
                                sendVoicePrompt(quickAskText)
                                quickAskText = ""
                            } label: {
                                Image(systemName: "arrow.up")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                    .frame(width: 28, height: 28)
                                    .background(FablePalette.blue, in: Circle())
                            }
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 46)
                        .fableGlassCapsule()
                    } else {
                        Button {
                            withAnimation(FableMotion.bouncy) { showingTextInput = true }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus")
                                    .font(.system(size: 16, weight: .medium))
                                Text("Ask Fable")
                                    .font(.system(size: 15))
                                Spacer()
                            }
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 16)
                            .frame(height: 46)
                            .fableGlassCapsule()
                        }
                        .buttonStyle(FablePressStyle())
                    }

                    Button {
                        isMuted.toggle()
                        if isMuted {
                            if voiceService.isRecording {
                                voiceService.toggleRecording { _ in }
                            }
                        } else {
                            toggleListening()
                        }
                    } label: {
                        Image(systemName: isMuted || !voiceService.isRecording ? "mic.slash" : "mic.fill")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(voiceService.isRecording && !isMuted ? FablePalette.blue : .primary)
                            .frame(width: 46, height: 46)
                            .fableGlassCircle()
                    }
                    .buttonStyle(FablePressStyle())

                    Button {
                        stopAllAudio()
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 46, height: 46)
                            .background(Color.primary, in: Circle())
                    }
                    .buttonStyle(FablePressStyle())
                }
                .padding(.horizontal, 18)
                .padding(.bottom, 18)
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.5).repeatForever(autoreverses: true)) {
                orbScale = 1.06
            }
            if !isMuted {
                toggleListening()
            }
        }
        .onChange(of: voiceService.isSpeaking) { speaking in
            if !speaking && !isThinking && !isMuted && !voiceService.isRecording {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    if !isMuted && !voiceService.isSpeaking && !voiceService.isRecording && !isThinking {
                        toggleListening()
                    }
                }
            }
        }
        .onDisappear {
            stopAllAudio()
        }
    }

    private var statusLabel: String {
        if isThinking { return "Thinking..." }
        if voiceService.isSpeaking { return "Speaking..." }
        if voiceService.isRecording { return "Listening..." }
        return "Tap orb to talk"
    }

    private func toggleListening() {
        guard !isMuted else { return }
        if voiceService.isRecording {
            voiceService.toggleRecording { transcript in
                liveTranscript = transcript
            }
            let spoken = liveTranscript.trimmingCharacters(in: .whitespacesAndNewlines)
            if !spoken.isEmpty {
                sendVoicePrompt(spoken)
            }
        } else {
            liveTranscript = ""
            voiceService.toggleRecording(
                onTranscription: { transcript in
                    liveTranscript = transcript
                },
                onAutoFinish: { spoken in
                    liveTranscript = spoken
                    sendVoicePrompt(spoken)
                }
            )
        }
    }

    private func sendVoicePrompt(_ prompt: String) {
        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isThinking else { return }
        isThinking = true
        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey,
            providerKind: settingsStore.settings.providerKind,
            customBaseURL: settingsStore.settings.customBaseURL,
            enableGoogleSearch: false,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: "You are FABLE in live voice conversation mode. Reply warmly, naturally, and concisely in 1-3 spoken sentences.",
            contextWindowLimit: 8,
            timeoutSeconds: 30,
            preferStreaming: true,
            maxRetries: 1
        )
        Task {
            do {
                var spokenOffset = 0
                let reply = try await container.aiClient.sendMessage(
                    prompt: trimmed,
                    images: [],
                    history: [],
                    options: options
                ) { event in
                    if case .receivingChunk(let partial) = event {
                        Task { @MainActor in
                            assistantReplyText = partial
                            if spokenOffset < partial.count {
                                let idx = partial.index(partial.startIndex, offsetBy: spokenOffset)
                                let unseen = String(partial[idx...])
                                if let r = unseen.rangeOfCharacter(from: CharacterSet(charactersIn: ".!?\n")) {
                                    let dist = unseen.distance(from: unseen.startIndex, to: r.upperBound)
                                    let sentence = String(unseen[..<r.upperBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                                    if sentence.count >= 4 {
                                        voiceService.speakHuman(sentence, geminiAPIKey: settingsStore.resolvedHumanVoiceKey)
                                        spokenOffset += dist
                                    }
                                }
                            }
                        }
                    }
                }
                await MainActor.run {
                    isThinking = false
                    let finalReply = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                    assistantReplyText = finalReply
                    if spokenOffset < finalReply.count {
                        let idx = finalReply.index(finalReply.startIndex, offsetBy: spokenOffset)
                        let rem = String(finalReply[idx...]).trimmingCharacters(in: .whitespacesAndNewlines)
                        if !rem.isEmpty { voiceService.speakHuman(rem, geminiAPIKey: settingsStore.resolvedHumanVoiceKey) }
                    }
                }
            } catch {
                await MainActor.run {
                    isThinking = false
                    assistantReplyText = error.localizedDescription
                }
            }
        }
    }

    private func stopAllAudio() {
        if voiceService.isRecording {
            voiceService.toggleRecording { _ in }
        }
        if voiceService.isSpeaking {
            voiceService.toggleSpeak("")
        }
    }
}
