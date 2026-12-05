import SwiftUI

/// Two-step onboarding matching the hand-drawn mockups (Scanned Documents-1.pdf):
/// Step 1: Welcome sheet with top emblem, heading, 3 feature rows, and blue CTA pill.
/// Step 2: "What should Fable call you?" with grey pill input and blue CTA pill.
struct OnboardingFlowView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @State private var step: Int = 0
    @State private var nameInput: String = ""
    @FocusState private var nameFieldFocused: Bool

    var body: some View {
        ZStack {
            FableAmbientBackground()

            if step == 0 {
                welcomeSheet
                    .transition(.opacity.combined(with: .move(edge: .leading)))
            } else {
                namePromptSheet
                    .transition(.opacity.combined(with: .move(edge: .trailing)))
            }
        }
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: step)
    }

    private var welcomeSheet: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 36)

            VStack(spacing: 28) {
                // Sheet drag handle
                Capsule()
                    .fill(Color.primary.opacity(0.16))
                    .frame(width: 38, height: 5)
                    .padding(.top, 12)

                // Top circular symbol matching sketch
                ZStack {
                    Circle()
                        .fill(FablePalette.blue.opacity(0.12))
                        .frame(width: 78, height: 78)
                    FableMark(strokeOnly: true, lineWidth: 2.3)
                        .frame(width: 38, height: 38)
                }
                .accessibilityHidden(true)

                Text("Welcome to Fable!")
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                VStack(alignment: .leading, spacing: 22) {
                    featureRow(
                        symbol: "bolt.horizontal.circle",
                        title: "Offline-First Workspace",
                        detail: "Read saved chats, write drafts, and organize your work anytime—even without internet."
                    )
                    featureRow(
                        symbol: "lock.shield",
                        title: "Your Own AI Backend",
                        detail: "Connects only to your configured HTTPS inference server with zero embedded third-party keys."
                    )
                    featureRow(
                        symbol: "doc.text.magnifyingglass",
                        title: "Real Document & Media Tools",
                        detail: "Extract text locally from PDF, TXT, and DOCX files and compress photos safely for older iPhones."
                    )
                }
                .padding(.horizontal, 26)

                Spacer(minLength: 16)

                Button {
                    step = 1
                } label: {
                    Text("Continue")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .fablePrimaryPill(radius: 26)
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 24)
                .padding(.bottom, 26)
                .accessibilityLabel("Continue to name setup")
            }
            .frame(maxWidth: .infinity)
            .fableGlass(radius: 34)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
    }

    private func featureRow(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .medium))
                .foregroundColor(FablePalette.blue)
                .frame(width: 42, height: 42)
                .background(FablePalette.blue.opacity(0.11), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                Text(detail)
                    .font(.system(size: 13.5))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var namePromptSheet: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 36)

            VStack(spacing: 24) {
                Capsule()
                    .fill(Color.primary.opacity(0.16))
                    .frame(width: 38, height: 5)
                    .padding(.top, 12)

                Spacer(minLength: 16)

                FableMark(strokeOnly: true, lineWidth: 2.3)
                    .frame(width: 52, height: 52)
                    .accessibilityHidden(true)

                Text("What should\nFable call you?")
                    .font(.system(size: 29, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)

                // Grey pill name input matching sketch
                TextField("Your name", text: $nameInput)
                    .font(.system(size: 16))
                    .multilineTextAlignment(.center)
                    .textInputAutocapitalization(.words)
                    .disableAutocorrection(true)
                    .focused($nameFieldFocused)
                    .submitLabel(.done)
                    .onSubmit(finishOnboarding)
                    .padding(.horizontal, 20)
                    .frame(height: 50)
                    .background(Color.primary.opacity(0.08), in: Capsule())
                    .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 0.8))
                    .padding(.horizontal, 28)
                    .accessibilityLabel("Your name")

                // Blue pill CTA matching sketch
                Button(action: finishOnboarding) {
                    Text(nameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Skip for now" : "Continue")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .fablePrimaryPill(radius: 25)
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 28)
                .accessibilityLabel("Finish onboarding")

                Spacer(minLength: 40)
            }
            .frame(maxWidth: .infinity)
            .fableGlass(radius: 34)
            .padding(.horizontal, 12)
            .padding(.bottom, 10)
        }
        .onAppear {
            nameInput = settingsStore.settings.userName
        }
    }

    private func finishOnboarding() {
        nameFieldFocused = false
        settingsStore.completeOnboarding(withName: nameInput)
    }
}
