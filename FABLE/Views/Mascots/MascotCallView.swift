import SwiftUI

/// iOS 27-style 1-on-1, Group Call, and Conference screen for Mascots
/// matching Screenshot_20261207-115424.jpg:
/// - "Calling..." / live timer + Mascot name(s)
/// - 3D / animated Mascot(s) stage (shoulder-to-shoulder in Conference/Group Call)
/// - Frosted glass live transcript / status banner
/// - 2x3 Liquid Glass call controls grid: Speaker, Add Mascot, Mute, More, Red End, Keypad
struct MascotCallView: View {
    let initialMascots: [FableMascotProfile]

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var mascotStore: MascotChatStore

    @State private var participants: [FableMascotProfile] = []
    @State private var activeSpeakerId: String?
    @State private var isConnected = false
    @State private var elapsedSeconds = 0
    @State private var isMuted = false
    @State private var isSpeakerOn = true
    @State private var isThinking = false
    @State private var showingAddMascot = false
    @State private var showingKeypad = false
    @State private var typedPrompt = ""
    @State private var liveCaption = "Connecting..."
    @State private var callTimer: Timer?
    @State private var isCallEnded = false

    private var primaryMascot: FableMascotProfile {
        participants.first ?? initialMascots.first ?? FableMascotProfile.catalog[0]
    }

    private var titleText: String {
        if participants.count > 1 {
            return participants.map { mascotStore.customization(for: $0).nickname }.joined(separator: ", ")
        }
        return mascotStore.customization(for: primaryMascot).fullName
    }

    private var formattedDuration: String {
        let mins = elapsedSeconds / 60
        let secs = elapsedSeconds % 60
        return String(format: "%02d:%02d", mins, secs)
    }

    var body: some View {
        ZStack {
            // Soft iOS 27 call poster gradient
            LinearGradient(
                colors: [
                    primaryMascot.primaryColor.opacity(0.75),
                    primaryMascot.primaryColor.opacity(0.42),
                    Color.black.opacity(0.85)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 0) {
                // Header: Calling / Duration + Name
                VStack(spacing: 4) {
                    Text(isConnected ? (participants.count > 1 ? "Conference · \(formattedDuration)" : formattedDuration) : "Calling...")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.white.opacity(0.85))

                    Text(titleText)
                        .font(.system(size: 30, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 24)
                }
                .padding(.top, 36)

                Spacer()

                // 3D / Animated Mascot Stage (1-on-1 or shoulder-to-shoulder Conference)
                if participants.count <= 1 {
                    MascotCharacterView(
                        mascot: primaryMascot,
                        verb: isThinking ? .dreaming : (container.voiceService.isSpeaking ? .singing : .staring),
                        size: 210,
                        animated: true
                    )
                    .scaleEffect(container.voiceService.isSpeaking ? 1.05 : 1.0)
                    .animation(.easeInOut(duration: 0.35), value: container.voiceService.isSpeaking)
                } else {
                    HStack(spacing: -24) {
                        ForEach(Array(participants.prefix(5).enumerated()), id: \.element.id) { idx, member in
                            let speakingThis = activeSpeakerId == member.id && container.voiceService.isSpeaking
                            MascotCharacterView(
                                mascot: member,
                                verb: speakingThis ? .singing : .cheering,
                                size: participants.count > 3 ? 96 : 122,
                                animated: true,
                                prefer3D: false
                            )
                            .offset(y: idx % 2 == 0 ? 0 : -8)
                            .scaleEffect(speakingThis ? 1.08 : 1.0)
                            .zIndex(speakingThis ? 10 : Double(5 - idx))
                            .animation(.easeInOut(duration: 0.3), value: activeSpeakerId)
                        }
                    }
                    .padding(.horizontal, 12)
                }

                Spacer()

                // Frosted Glass Live Caption / Transcript Card (matching Screenshot_20261207-115424.jpg)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(isThinking ? Color.yellow : (container.voiceService.isRecording ? Color.green : Color.white.opacity(0.8)))
                            .frame(width: 7, height: 7)
                        Text(isThinking ? "Thinking..." : (container.voiceService.isRecording ? "Listening..." : (container.voiceService.isSpeaking ? "Speaking" : "Live Call")))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(.white.opacity(0.8))
                    }
                    Text(liveCaption)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(3)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.white.opacity(0.28), lineWidth: 1)
                )
                .padding(.horizontal, 22)
                .padding(.bottom, 18)

                if showingKeypad {
                    HStack(spacing: 8) {
                        TextField("Type to say something...", text: $typedPrompt)
                            .font(.system(size: 15))
                            .foregroundColor(.white)
                            .submitLabel(.send)
                            .onSubmit(sendTypedPrompt)

                        Button(action: sendTypedPrompt) {
                            Image(systemName: "arrow.up.circle.fill")
                                .font(.system(size: 26))
                                .foregroundColor(.white)
                        }
                        .disabled(typedPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.horizontal, 24)
                    .padding(.bottom, 14)
                }

                // 2x3 iOS 27 Glass Call Controls Grid
                VStack(spacing: 18) {
                    HStack(spacing: 28) {
                        callControlButton(
                            icon: isSpeakerOn ? "speaker.wave.3.fill" : "speaker.slash.fill",
                            label: "Speaker",
                            active: isSpeakerOn
                        ) {
                            isSpeakerOn.toggle()
                        }

                        callControlButton(
                            icon: "person.badge.plus",
                            label: "Conference",
                            active: participants.count > 1
                        ) {
                            showingAddMascot = true
                        }

                        callControlButton(
                            icon: isMuted ? "mic.slash.fill" : "mic.fill",
                            label: "Mute",
                            active: isMuted
                        ) {
                            isMuted.toggle()
                            if isMuted {
                                container.voiceService.stopRecording()
                            } else {
                                startListeningLoop()
                            }
                        }
                    }

                    HStack(spacing: 28) {
                        callControlButton(
                            icon: "ellipsis",
                            label: "Greet",
                            active: false
                        ) {
                            Task { await respondToUser("Hey everyone, give me a quick hype update!") }
                        }

                        // Red End Call Button
                        Button {
                            endCall()
                        } label: {
                            VStack(spacing: 6) {
                                Circle()
                                    .fill(Color(red: 1.0, green: 0.23, blue: 0.19))
                                    .frame(width: 66, height: 66)
                                    .overlay(
                                        Image(systemName: "phone.down.fill")
                                            .font(.system(size: 24, weight: .semibold))
                                            .foregroundColor(.white)
                                    )
                                Text("End")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.white.opacity(0.9))
                            }
                        }
                        .buttonStyle(FablePressStyle())

                        callControlButton(
                            icon: "circle.grid.3x3.fill",
                            label: "Keypad",
                            active: showingKeypad
                        ) {
                            withAnimation(FableMotion.bouncy) {
                                showingKeypad.toggle()
                            }
                        }
                    }
                }
                .padding(.bottom, 34)
            }
        }
        .sheet(isPresented: $showingAddMascot) {
            NavigationView {
                List {
                    Section(header: Text("Add Mascots to Conference")) {
                        ForEach(FableMascotProfile.catalog) { m in
                            let joined = participants.contains(where: { $0.id == m.id })
                            Button {
                                if joined && participants.count > 1 {
                                    participants.removeAll(where: { $0.id == m.id })
                                } else if !joined {
                                    participants.append(m)
                                    liveCaption = "\(m.name) joined the conference!"
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    MascotCharacterView(mascot: m, size: 34, animated: false)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(mascotStore.customization(for: m).fullName)
                                            .font(.system(size: 15, weight: .semibold))
                                            .foregroundColor(.primary)
                                        Text(m.tagline)
                                            .font(.system(size: 12))
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: joined ? "checkmark.circle.fill" : "plus.circle")
                                        .foregroundColor(joined ? .green : FablePalette.blue)
                                }
                            }
                        }
                    }
                }
                .navigationTitle("Conference")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showingAddMascot = false }
                    }
                }
            }
        }
        .onAppear {
            isCallEnded = false
            participants = initialMascots.isEmpty ? [FableMascotProfile.catalog[0]] : initialMascots
            activeSpeakerId = participants.first?.id
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                guard !isCallEnded else { return }
                isConnected = true
                liveCaption = participants.count > 1
                    ? "Conference ready! All \(participants.count) mascots are listening."
                    : "Hey! I'm on the line — what's up?"
                callTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                    elapsedSeconds += 1
                }
                if !isMuted {
                    startListeningLoop()
                }
            }
        }
        .onChange(of: container.voiceService.isSpeaking) { speaking in
            if !speaking && isConnected && !isCallEnded && !isMuted && !isThinking {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    if !isCallEnded && !isMuted && !isThinking && !container.voiceService.isSpeaking {
                        startListeningLoop()
                    }
                }
            }
        }
        .onDisappear {
            isCallEnded = true
            callTimer?.invalidate()
            callTimer = nil
            container.voiceService.stopRecording()
            container.voiceService.stopSpeaking()
        }
    }

    private func callControlButton(icon: String, label: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button {
            FableHaptics.light()
            action()
        } label: {
            VStack(spacing: 6) {
                Circle()
                    .fill(active ? Color.white.opacity(0.32) : Color.white.opacity(0.16))
                    .frame(width: 66, height: 66)
                    .overlay(
                        Circle().stroke(Color.white.opacity(0.22), lineWidth: 1)
                    )
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 22, weight: .semibold))
                            .foregroundColor(.white)
                    )
                Text(label)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.white.opacity(0.9))
            }
        }
        .buttonStyle(FablePressStyle())
    }

    private func startListeningLoop() {
        guard !isMuted, !isThinking else { return }
        container.voiceService.startRecording(
            onTranscription: { partial in
                if !partial.isEmpty {
                    liveCaption = partial
                }
            },
            onAutoFinish: { finalSpoken in
                Task {
                    await respondToUser(finalSpoken)
                }
            }
        )
    }

    private func sendTypedPrompt() {
        let text = typedPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        typedPrompt = ""
        showingKeypad = false
        Task {
            await respondToUser(text)
        }
    }

    private func respondToUser(_ spokenText: String) async {
        guard !isThinking else { return }
        isThinking = true
        liveCaption = spokenText

        let responder = participants.randomElement() ?? primaryMascot
        activeSpeakerId = responder.id

        guard container.settingsStore.hasAPIKeyConfigured else {
            let fallback = "\(responder.name): I heard \"\(spokenText)\"! Add an API key in Settings for live voice AI replies."
            liveCaption = fallback
            if isSpeakerOn {
                container.voiceService.speakHuman(fallback, geminiAPIKey: container.settingsStore.resolvedHumanVoiceKey, voiceProfile: responder.voiceProfile)
            }
            isThinking = false
            return
        }

        let custom = mascotStore.customization(for: responder)
        let teamContext = participants.count > 1
            ? "You are on a live group conference call with: \(participants.map(\.name).joined(separator: ", "))."
            : "You are on a live 1-on-1 phone call with the user."
        let sys = """
        \(responder.personaPrompt)
        Full name: \(custom.fullName), Nickname: \(custom.nickname).
        Assigned work: \(custom.customWork.isEmpty ? responder.tagline : custom.customWork).
        \(teamContext)
        Speak naturally like a real phone call in 1-2 short, warm, spoken sentences. Do not use markdown or emojis.
        """

        let options = AIRequestOptions(
            apiKey: container.settingsStore.geminiAPIKey,
            providerKind: container.settingsStore.settings.providerKind,
            customBaseURL: container.settingsStore.settings.customBaseURL,
            enableGoogleSearch: custom.liveSearchEnabled,
            modelName: container.settingsStore.settings.geminiModel,
            systemInstruction: sys,
            contextWindowLimit: 6,
            timeoutSeconds: 20,
            preferStreaming: false,
            maxRetries: 0
        )

        do {
            let reply = try await container.aiClient.sendMessage(
                prompt: spokenText,
                images: [],
                history: [],
                options: options,
                onEvent: { _ in }
            )
            let cleaned = reply.trimmingCharacters(in: .whitespacesAndNewlines)
            liveCaption = "\(responder.name): \(cleaned)"
            if isSpeakerOn {
                container.voiceService.speakHuman(cleaned, geminiAPIKey: container.settingsStore.resolvedHumanVoiceKey, voiceProfile: responder.voiceProfile)
            }
        } catch {
            liveCaption = "\(responder.name): Connection hiccup — say that again?"
        }

        isThinking = false
        if !isMuted {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                if !container.voiceService.isSpeaking && !isMuted {
                    startListeningLoop()
                }
            }
        }
    }

    private func endCall() {
        FableHaptics.light()
        isCallEnded = true
        callTimer?.invalidate()
        callTimer = nil
        container.voiceService.stopRecording()
        container.voiceService.stopSpeaking()
        dismiss()
    }
}
