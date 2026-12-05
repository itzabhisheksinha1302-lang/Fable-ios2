import SwiftUI

/// Settings screen matching the hand-drawn mockup (Scanned Documents.pdf p.2 middle):
/// < Settings header, expandable Liquid Glass configuration card with (i) info button,
/// input field, and Confirm button — wired strictly to FABLE's provider-independent AI backend
/// (no third-party API keys) plus real persisted local settings.
struct SettingsView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var networkMonitor: NetworkMonitor
    @EnvironmentObject private var router: AppRouter

    @State private var showingEndpointEditor = false
    @State private var endpointInput = ""
    @State private var authTokenInput = ""
    @State private var userNameInput = ""
    @State private var endpointFeedback: String?
    @State private var showingClearDataAlert = false

    var body: some View {
        VStack(spacing: 0) {
            // Header: < Settings
            HStack {
                Button {
                    router.navigate(to: .home)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 38, height: 38)
                        .fableGlassCapsule()
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Back to Home")

                Text("Settings")
                    .font(.system(size: 26, weight: .bold, design: .rounded))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    // AI Backend card matching mockup (tapping opens input + Confirm card)
                    aiBackendCard

                    // Profile card
                    profileCard

                    // AI Request Behavior card
                    behaviorCard

                    // Network & Local Data card
                    networkAndStorageCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
        }
        .onAppear {
            endpointInput = settingsStore.settings.customEndpointURL
            authTokenInput = settingsStore.backendAuthToken ?? ""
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

    private var aiBackendCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                    showingEndpointEditor.toggle()
                }
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("FABLE AI Endpoint")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                        Text(settingsStore.isEndpointConfigured
                             ? (settingsStore.resolvedEndpointURL?.host ?? "Configured")
                             : "Not configured (Offline-only mode)")
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "info.circle")
                        .font(.system(size: 18))
                        .foregroundColor(FablePalette.blue)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if showingEndpointEditor {
                VStack(spacing: 10) {
                    TextField("https://your-fable-backend.example/v1/chat", text: $endpointInput)
                        .font(.system(size: 14))
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.primary.opacity(0.06), in: Capsule())

                    SecureField("Optional App Auth Token (Keychain)", text: $authTokenInput)
                        .font(.system(size: 14))
                        .textInputAutocapitalization(.never)
                        .disableAutocorrection(true)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .background(Color.primary.opacity(0.06), in: Capsule())

                    Button {
                        saveEndpointConfig()
                    } label: {
                        Text("Confirm")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .fablePrimaryPill(radius: 22)
                    }
                    .buttonStyle(FablePressStyle())

                    if settingsStore.isEndpointConfigured {
                        Button {
                            viewModel.verifyBackendHealth()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "waveform.path.ecg")
                                Text("Check Backend Health")
                            }
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundColor(FablePalette.blue)
                        }
                        .padding(.top, 2)
                    }
                }
                .padding(.top, 4)
            }

            if let feedback = endpointFeedback {
                Text(feedback)
                    .font(.system(size: 12))
                    .foregroundColor(feedback.contains("Saved") ? .green : .red)
            }

            if let reachable = viewModel.backendReachable {
                HStack(spacing: 6) {
                    Circle()
                        .fill(reachable ? Color.green : Color.orange)
                        .frame(width: 8, height: 8)
                    Text(reachable ? "Backend responded to /health" : "Backend did not respond to /health")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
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
                    .padding(.horizontal, 14)
                    .frame(height: 42)
                    .background(Color.primary.opacity(0.06), in: Capsule())

                Button("Save") {
                    settingsStore.updateUserName(userNameInput)
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .frame(height: 42)
                .fablePrimaryPill(radius: 21)
                .buttonStyle(FablePressStyle())
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
    }

    private var behaviorCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("AI Context & Requests")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.secondary)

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

            Toggle(isOn: Binding(
                get: { settingsStore.settings.thinkHarderDefault },
                set: {
                    settingsStore.updateThinkHarderDefault($0)
                    viewModel.thinkHarderEnabled = $0
                }
            )) {
                Text("Think harder by default")
                    .font(.system(size: 14.5))
            }
        }
        .padding(16)
        .fableGlass(radius: 24)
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
        .fableGlass(radius: 24)
    }

    private func saveEndpointConfig() {
        do {
            try settingsStore.updateEndpoint(endpointInput)
            settingsStore.updateBackendAuthToken(authTokenInput)
            endpointFeedback = endpointInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? "Saved. Endpoint cleared."
                : "Saved HTTPS endpoint."
        } catch {
            endpointFeedback = error.localizedDescription
        }
    }
}
