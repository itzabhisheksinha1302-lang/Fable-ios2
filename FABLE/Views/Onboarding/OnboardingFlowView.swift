import SwiftUI

/// Two-step onboarding matching iOS 27 splash/welcome screens (Screenshot_20261206-100552.jpg & 100640.jpg):
/// Left-aligned bold title, unboxed vibrant blue SF Symbols, bottom-to-up sweep, and solid blue Continue pill.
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
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                namePromptSheet
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(FableMotion.sheetBouncy, value: step)
    }

    private var welcomeSheet: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 28)

            VStack(alignment: .leading, spacing: 26) {
                HStack {
                    Spacer()
                    Capsule()
                        .fill(Color.primary.opacity(0.18))
                        .frame(width: 38, height: 5)
                    Spacer()
                }
                .padding(.top, 12)

                VStack(alignment: .leading, spacing: 10) {
                    FableMark()
                        .frame(width: 40, height: 40)
                        .accessibilityHidden(true)

                    Text("What's New in Fable")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 26)

                VStack(alignment: .leading, spacing: 22) {
                    featureRow(
                        symbol: "sparkles",
                        title: "Intelligent Conversations",
                        detail: "Stream Gemini responses in real time with editorial typography, inline charts, and structured cards."
                    )
                    featureRow(
                        symbol: "square.grid.2x2",
                        title: "Auto-Generated Work Bento",
                        detail: "Tasks and research completed by Fable are organized automatically in your offline Work workspace."
                    )
                    featureRow(
                        symbol: "puzzlepiece.extension",
                        title: "Plugins, Skills & Connectors",
                        detail: "Connect external tools in Safari and customize Fable's behavior with your Keychain-secured API key."
                    )
                }
                .padding(.horizontal, 26)

                Spacer(minLength: 16)

                Button {
                    withAnimation(FableMotion.sheetBouncy) {
                        step = 1
                    }
                } label: {
                    Text("Continue")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .fablePrimaryPill()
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
                .font(.system(size: 23, weight: .regular))
                .foregroundColor(FablePalette.blue)
                .frame(width: 32, height: 32, alignment: .center)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15.5, weight: .semibold))
                    .foregroundColor(.primary)
                Text(detail)
                    .font(.system(size: 13.5))
                    .foregroundColor(.secondary)
                    .lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var namePromptSheet: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 28)

            VStack(spacing: 24) {
                Capsule()
                    .fill(Color.primary.opacity(0.18))
                    .frame(width: 38, height: 5)
                    .padding(.top, 12)

                Spacer(minLength: 16)

                FableMark()
                    .frame(width: 52, height: 52)
                    .accessibilityHidden(true)

                Text("What should\nFable call you?")
                    .font(.system(size: 29, weight: .semibold))
                    .multilineTextAlignment(.center)
                    .foregroundColor(.primary)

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
                    .fableGlassCapsule()
                    .padding(.horizontal, 28)
                    .accessibilityLabel("Your name")

                Button(action: finishOnboarding) {
                    Text(nameInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Skip for now" : "Continue")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 50)
                        .fablePrimaryPill()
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
