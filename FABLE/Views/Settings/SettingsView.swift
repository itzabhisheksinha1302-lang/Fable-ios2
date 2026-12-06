import SwiftUI

/// Settings screen matching the hand-drawn expandable Gemini API Key card:
/// < Settings header, expandable Liquid Glass card with (i) icon,
/// Enter API key pill field, Confirm blue pill button, plus Model, Context, and Storage.
struct SettingsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var router: AppRouter

    @State private var showingKeyEditor = true
    @State private var apiKeyInput = ""
    @State private var voiceKeyInput = ""
    @State private var userNameInput = ""
    @State private var keyFeedback: String?
    @State private var showingClearDataAlert = false
    @State private var liveModels: [String] = []
    @State private var isLoadingLiveModels = false
    @State private var liveModelsError: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCircle()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Back to Home")

                Text("Settings")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    geminiKeyCard
                    modelAndBehaviorCard
                    profileCard
                    networkAndStorageCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
        }
        .onAppear {
            apiKeyInput = settingsStore.geminiAPIKey ?? ""
            voiceKeyInput = settingsStore.humanVoiceAPIKey ?? ""
            userNameInput = settingsStore.settings.userName
        }
        .alert("Delete all local data?", isPresented: $showingClearDataAlert) {
            Button("Cancel", role: .cancel) {}
            Button("Delete All", role: .destructive) {
                viewModel.deleteAllData()
            }
        } message: {
            Text("This permanently removes all saved conversations, drafts, attachments, and Work notes from this device.")
        }
    }

    private var geminiKeyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    showingKeyEditor.toggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("API Key")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                        Text(settingsStore.hasAPIKeyConfigured
                             ? "Saved in iOS Keychain"
                             : "Not configured (Required for AI replies)")
                            .font(.system(size: 12.5))
                            .foregroundColor(settingsStore.hasAPIKeyConfigured ? .green : .secondary)
                    }
                    Spacer()
                    Image(systemName: "info.circle")
                        .font(.system(size: 18))
                        .foregroundColor(FablePalette.blue)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showingKeyEditor {
                VStack(spacing: 10) {
                    SecureField("Enter API Key", text: $apiKeyInput)
                        .font(.system(size: 14.5))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .padding(.horizontal, 16)
                        .frame(height: 46)
                        .fableGlassCapsule()

                    Button {
                        saveAPIKey()
                    } label: {
                        Text("Confirm")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 46)
                            .fablePrimaryPill()
                    }
                    .buttonStyle(FablePressStyle())
                }
                .padding(.top, 4)
            }

            if let feedback = keyFeedback {
                Text(feedback)
                    .font(.system(size: 12))
                    .foregroundColor(feedback.contains("Cleared") ? .orange : .green)
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private var modelAndBehaviorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Model & Requests")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)

            Picker("AI Provider", selection: Binding(
                get: { settingsStore.settings.providerKind },
                set: { settingsStore.updateProviderKind($0) }
            )) {
                ForEach(AIProviderKind.allCases, id: \.self) { kind in
                    Text(kind.rawValue).tag(kind)
                }
            }
            .pickerStyle(.menu)

            if settingsStore.settings.providerKind == .openAICompatible {
                TextField("https://api.groq.com/openai/v1/chat/completions", text: Binding(
                    get: { settingsStore.settings.customBaseURL },
                    set: { settingsStore.updateCustomBaseURL($0) }
                ))
                .font(.system(size: 13.5))
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .frame(height: 42)
                .fableGlassCapsule()

                TextField("Model (e.g. llama-3.3-70b-versatile)", text: Binding(
                    get: { settingsStore.settings.geminiModel },
                    set: { settingsStore.updateGeminiModel($0) }
                ))
                .font(.system(size: 13.5))
                .textInputAutocapitalization(.never)
                .disableAutocorrection(true)
                .padding(.horizontal, 14)
                .frame(height: 42)
                .fableGlassCapsule()
            } else {
                Picker("Gemini Model", selection: Binding(
                    get: { settingsStore.settings.geminiModel },
                    set: { settingsStore.updateGeminiModel($0) }
                )) {
                    ForEach(AppSettings.availableModels, id: \.self) { model in
                        Text(model).tag(model)
                    }
                }
                .pickerStyle(.menu)
            }

                HStack(spacing: 8) {
                    SecureField("ElevenLabs or Gemini Key for Human Voice", text: $voiceKeyInput)
                        .font(.system(size: 13.5))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .padding(.horizontal, 14)
                        .frame(height: 42)
                        .fableGlassCapsule()

                    Button("Save") {
                        settingsStore.saveHumanVoiceAPIKey(voiceKeyInput)
                        FableHaptics.success()
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .fablePrimaryPill()
                }

            HStack(spacing: 10) {
                Button {
                    loadLiveModels()
                } label: {
                    HStack(spacing: 6) {
                        if isLoadingLiveModels {
                            ProgressView().scaleEffect(0.75)
                        } else {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12.5, weight: .semibold))
                        }
                        Text(isLoadingLiveModels ? "Loading models..." : "Load Live Models")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(FablePalette.blue)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .disabled(isLoadingLiveModels)

                if !liveModels.isEmpty {
                    Menu {
                        ForEach(liveModels, id: \.self) { modelId in
                            Button {
                                settingsStore.updateGeminiModel(modelId)
                            } label: {
                                if settingsStore.settings.geminiModel == modelId {
                                    Label(modelId, systemImage: "checkmark")
                                } else {
                                    Text(modelId)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text("\(liveModels.count) Live")
                                .font(.system(size: 12.5, weight: .semibold))
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundColor(.green)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .fableGlassCapsule()
                    }
                }
                Spacer()
            }

            if let err = liveModelsError {
                Text(err)
                    .font(.system(size: 11.5))
                    .foregroundColor(.red)
            }

            Stepper(
                value: Binding(
                    get: { settingsStore.settings.contextWindowLimit },
                    set: { settingsStore.updateContextWindowLimit($0) }
                ),
                in: 4...100,
                step: 4
            ) {
                HStack {
                    Text("Context window")
                        .font(.system(size: 14.5))
                    Spacer()
                    Text("\(settingsStore.settings.contextWindowLimit) msgs")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }

            Stepper(
                value: Binding(
                    get: { settingsStore.settings.requestTimeoutSeconds },
                    set: { settingsStore.updateRequestTimeout($0) }
                ),
                in: 15...180,
                step: 15
            ) {
                HStack {
                    Text("Request timeout")
                        .font(.system(size: 14.5))
                    Spacer()
                    Text("\(settingsStore.settings.requestTimeoutSeconds)s")
                        .font(.system(size: 13.5, weight: .medium))
                        .foregroundColor(.secondary)
                }
            }

            Toggle(isOn: Binding(
                get: { settingsStore.settings.streamingEnabled },
                set: { settingsStore.updateStreamingEnabled($0) }
            )) {
                Text("Stream responses (SSE)")
                    .font(.system(size: 14.5))
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Profile")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)

            HStack(spacing: 10) {
                TextField("Your name", text: $userNameInput)
                    .font(.system(size: 15))
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 16)
                    .frame(height: 44)
                    .fableGlassCapsule()

                Button("Save") {
                    settingsStore.updateUserName(userNameInput)
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 18)
                .frame(height: 44)
                .fablePrimaryPill()
                .buttonStyle(FablePressStyle())
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private var networkAndStorageCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Offline & Storage")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)

            HStack {
                Text("Network status")
                    .font(.system(size: 14.5))
                Spacer()
                Text(networkMonitor.connectionKind.rawValue)
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(networkMonitor.isOnline ? .green : .orange)
            }

            HStack {
                Text("Saved conversations")
                    .font(.system(size: 14.5))
                Spacer()
                Text("\(viewModel.conversations.count)")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(.secondary)
            }

            Divider().opacity(0.35)

            Button(role: .destructive) {
                showingClearDataAlert = true
            } label: {
                HStack {
                    Image(systemName: "trash")
                    Text("Delete All Local Conversations & Files")
                        .font(.system(size: 14.5, weight: .medium))
                }
                .foregroundColor(.red)
            }
        }
        .padding(16)
        .fableGlass(radius: 26)
    }

    private func loadLiveModels() {
        isLoadingLiveModels = true
        liveModelsError = nil
        let key = settingsStore.geminiAPIKey ?? ""
        let kind = settingsStore.settings.providerKind
        let base = settingsStore.settings.customBaseURL
        Task {
            do {
                let fetched = try await container.aiClient.fetchLiveModels(
                    apiKey: key,
                    providerKind: kind,
                    customBaseURL: base
                )
                await MainActor.run {
                    liveModels = fetched
                    isLoadingLiveModels = false
                    if fetched.isEmpty {
                        liveModelsError = "No active models returned."
                    }
                }
            } catch {
                await MainActor.run {
                    isLoadingLiveModels = false
                    liveModelsError = error.localizedDescription
                }
            }
        }
    }

    private func saveAPIKey() {
        let trimmed = apiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        settingsStore.updateAPIKey(trimmed)
        keyFeedback = trimmed.isEmpty ? "Cleared Gemini API key." : "Saved Gemini API key securely to Keychain."
    }
}
