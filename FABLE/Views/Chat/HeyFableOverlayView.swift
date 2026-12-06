import SwiftUI

/// iOS 27 Siri AI-style floating top Liquid Glass orb & card matching
/// Screenshot_20261206-190904.jpg, 190915.jpg, 190953.jpg, and 190957.jpg:
/// Drops from top, listens or accepts typed prompt, streams reply inside the top Liquid Glass card,
/// shows a `Show Results` pill, and speaks aloud sentence-by-sentence as it types.
struct HeyFableOverlayView: View {
    let onDismiss: () -> Void
    let onShowInChat: (String, String) -> Void

    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var voiceService: VoiceInputService

    @State private var promptText = ""
    @State private var replyText = ""
    @State private var isThinking = false
    @State private var orbPulse = false
    @State private var spokenOffset = 0
    @FocusState private var fieldFocused: Bool

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.22)
                .ignoresSafeArea()
                .onTapGesture {
                    stopVoice()
                    onDismiss()
                }

            VStack(spacing: 10) {
                // Top glowing Liquid Glass Siri-style Orb
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: [
                                    Color.white.opacity(0.95),
                                    Color(red: 0.55, green: 0.78, blue: 1.0).opacity(0.65),
                                    Color(red: 0.16, green: 0.36, blue: 0.75).opacity(0.45)
                                ],
                                center: .topLeading,
                                startRadius: 6,
                                endRadius: 48
                            )
                        )
                        .frame(width: 68, height: 68)
                        .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.2))
                        .shadow(color: Color(red: 0.28, green: 0.60, blue: 1.0).opacity(0.45), radius: 18, x: 0, y: 6)
                        .scaleEffect(orbPulse ? 1.07 : 0.96)
                }
                .padding(.top, 12)
                .onTapGesture {
                    toggleListen()
                }

                // Dark/Frosted Liquid Glass floating response & input card
                VStack(alignment: .leading, spacing: 12) {
                    if !replyText.isEmpty || isThinking {
                        Text(replyText.isEmpty ? "Thinking..." : replyText)
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    HStack(spacing: 8) {
                        TextField("Ask Fable...", text: $promptText)
                            .font(.system(size: 15))
                            .foregroundColor(.white)
                            .tint(Color(red: 0.45, green: 0.78, blue: 1.0))
                            .focused($fieldFocused)
                            .submitLabel(.send)
                            .onSubmit { sendHeyFable() }

                        Button {
                            toggleListen()
                        } label: {
                            Image(systemName: voiceService.isRecording ? "waveform.circle.fill" : "mic.fill")
                                .font(.system(size: 16))
                                .foregroundColor(voiceService.isRecording ? .red : .white.opacity(0.85))
                        }

                        if !promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button {
                                sendHeyFable()
                            } label: {
                                Image(systemName: "arrow.up.circle.fill")
                                    .font(.system(size: 20))
                                    .foregroundColor(Color(red: 0.35, green: 0.72, blue: 1.0))
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(18)
                .background(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(Color.black.opacity(0.76))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .stroke(Color.white.opacity(0.22), lineWidth: 1)
                )
                .padding(.horizontal, 16)

                if !replyText.isEmpty && !isThinking {
                    Button {
                        let p = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
                        let r = replyText
                        stopVoice()
                        onShowInChat(p.isEmpty ? "Hey Fable" : p, r)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "square.grid.2x2.fill")
                                .font(.system(size: 12))
                                .foregroundColor(Color(red: 0.35, green: 0.78, blue: 1.0))
                            Text("Show Results")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.68), in: Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))
                    }
                    .buttonStyle(FablePressStyle())
                }

                Spacer()
            }
        }
        .onAppear {
            withAnimation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true)) {
                orbPulse = true
            }
            voiceService.stopWakeWordListening()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                toggleListen()
            }
        }
        .onDisappear {
            stopVoice()
        }
    }

    private func toggleListen() {
        if voiceService.isRecording {
            voiceService.toggleRecording { transcript in
                promptText = transcript
            }
            if !promptText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                sendHeyFable()
            }
        } else {
            voiceService.toggleRecording(
                onTranscription: { transcript in
                    promptText = transcript
                },
                onAutoFinish: { spoken in
                    promptText = spoken
                    sendHeyFable()
                }
            )
        }
    }

    private func sendHeyFable() {
        let query = promptText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, !isThinking else { return }
        if voiceService.isRecording {
            voiceService.toggleRecording { _ in }
        }
        voiceService.stopSpeaking()
        isThinking = true
        replyText = ""
        spokenOffset = 0

        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey,
            providerKind: settingsStore.settings.providerKind,
            customBaseURL: settingsStore.settings.customBaseURL,
            enableGoogleSearch: true,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: "You are FABLE in Siri-style Hey Fable quick overlay mode. Answer warmly, directly, and conversationally in 1-3 clear sentences.",
            contextWindowLimit: 6,
            timeoutSeconds: 30,
            preferStreaming: true,
            maxRetries: 1
        )

        Task {
            do {
                let finalReply = try await container.aiClient.sendMessage(
                    prompt: query,
                    images: [],
                    history: [],
                    options: options
                ) { event in
                    Task { @MainActor in
                        if case .receivingChunk(let partial) = event {
                            replyText = partial
                            speakCompletedSentences(from: partial)
                        }
                    }
                }
                await MainActor.run {
                    isThinking = false
                    replyText = finalReply.trimmingCharacters(in: .whitespacesAndNewlines)
                    speakCompletedSentences(from: replyText, flushRemainder: true)
                }
            } catch {
                await MainActor.run {
                    isThinking = false
                    replyText = error.localizedDescription
                }
            }
        }
    }

    private func speakCompletedSentences(from full: String, flushRemainder: Bool = false) {
        guard spokenOffset < full.count else { return }
        let startIdx = full.index(full.startIndex, offsetBy: spokenOffset)
        let unseen = String(full[startIdx...])
        if flushRemainder {
            let trimmed = unseen.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                voiceService.speakHuman(trimmed, geminiAPIKey: settingsStore.resolvedHumanVoiceKey)
                spokenOffset = full.count
            }
            return
        }
        if let punctRange = unseen.rangeOfCharacter(from: CharacterSet(charactersIn: ".!?\n")) {
            let endOffset = unseen.distance(from: unseen.startIndex, to: punctRange.upperBound)
            let sentence = String(unseen[..<punctRange.upperBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if sentence.count >= 4 {
                voiceService.speakHuman(sentence, geminiAPIKey: settingsStore.resolvedHumanVoiceKey)
                spokenOffset += endOffset
            }
        }
    }

    private func stopVoice() {
        if voiceService.isRecording {
            voiceService.toggleRecording { _ in }
        }
        voiceService.stopSpeaking()
    }
}
