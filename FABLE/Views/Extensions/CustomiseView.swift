import SwiftUI

struct CustomiseView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    @State private var instructionsDraft = ""
    @State private var savedBanner = false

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

                Text("Customise")
                    .font(.system(size: 26, weight: .bold))
                    .padding(.leading, 6)

                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 14)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Response Typography")
                            .font(.system(size: 15, weight: .semibold))

                        Picker("Response Font", selection: Binding(
                            get: { settingsStore.settings.responseFontStyle },
                            set: { settingsStore.updateResponseFontStyle($0) }
                        )) {
                            ForEach(ResponseFontStyle.allCases, id: \.self) { style in
                                Text(style.rawValue).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                    }
                    .padding(16)
                    .fableGlass(radius: 24)

                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text("Style and tone")
                                .font(.system(size: 15, weight: .semibold))
                            Spacer()
                            Picker("Tone", selection: Binding(
                                get: { settingsStore.settings.personalityTone },
                                set: { settingsStore.updatePersonalityTone($0) }
                            )) {
                                Text("Warm & Expressive").tag("Warm & Expressive")
                                Text("Playful & Witty").tag("Playful & Witty")
                                Text("Balanced").tag("Balanced")
                                Text("Concise & Direct").tag("Concise & Direct")
                            }
                            .pickerStyle(.menu)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Warmth")
                                .font(.system(size: 14))
                            Slider(value: Binding(
                                get: { settingsStore.settings.warmthLevel },
                                set: { settingsStore.updateWarmthLevel($0) }
                            ), in: 0...1)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Enthusiasm")
                                .font(.system(size: 14))
                            Slider(value: Binding(
                                get: { settingsStore.settings.enthusiasmLevel },
                                set: { settingsStore.updateEnthusiasmLevel($0) }
                            ), in: 0...1)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text("Emoji")
                                .font(.system(size: 14))
                            Slider(value: Binding(
                                get: { settingsStore.settings.emojiLevel },
                                set: { settingsStore.updateEmojiLevel($0) }
                            ), in: 0...1)
                        }
                    }
                    .padding(16)
                    .fableGlass(radius: 24)

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Custom System Instructions")
                            .font(.system(size: 15, weight: .semibold))
                        Text("FABLE includes these instructions with every Gemini request.")
                            .font(.system(size: 12.5))
                            .foregroundColor(.secondary)

                        TextEditor(text: $instructionsDraft)
                            .font(.system(size: 14.5))
                            .frame(minHeight: 140)
                            .padding(10)
                            .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

                        Button {
                            settingsStore.updateCustomInstructions(instructionsDraft)
                            savedBanner = true
                        } label: {
                            Text("Save Instructions")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                                .fablePrimaryPill()
                        }
                        .buttonStyle(FablePressStyle())

                        if savedBanner {
                            Text("Saved custom instructions.")
                                .font(.system(size: 12))
                                .foregroundColor(.green)
                        }
                    }
                    .padding(16)
                    .fableGlass(radius: 24)

                    VStack(alignment: .leading, spacing: 12) {
                        Toggle(isOn: Binding(
                            get: { settingsStore.settings.thinkHarderDefault },
                            set: {
                                settingsStore.updateThinkHarderDefault($0)
                                viewModel.thinkHarderEnabled = $0
                            }
                        )) {
                            Text("Think harder by default")
                                .font(.system(size: 15))
                        }
                    }
                    .padding(16)
                    .fableGlass(radius: 24)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            instructionsDraft = settingsStore.settings.customInstructions
        }
    }
}
