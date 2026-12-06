import SwiftUI

/// Main Home / New Chat landing view with keyboard-safe bottom composer,
/// SF Pro typography, and Liquid Glass Capsule/Circle controls.
struct HomeView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var voiceService: VoiceInputService

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Spacer(minLength: 48)

                FableMascotView(mood: voiceService.isRecording ? .listening : (viewModel.isCurrentConversationLoading ? .thinking : .idle))

                Text(viewModel.greetingText)
                    .font(.system(size: 30, weight: .medium))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                Text(viewModel.homeStatusSummary)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 7)
                    .fableGlassCapsule()
                    .accessibilityLabel("Status: \(viewModel.homeStatusSummary)")

                Spacer(minLength: 24)
            }
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["Research iOS 27", "Make a chart", "Quiz me", "Draft a PDF"], id: \.self) { prompt in
                            Button {
                                FableHaptics.light()
                                viewModel.draftText = prompt
                            } label: {
                                Text(prompt)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.primary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .fableGlassCapsule()
                            }
                            .buttonStyle(FablePressStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                }

                modeToggle

                if let error = viewModel.bannerError {
                    Text(error)
                        .font(.system(size: 12))
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 20)
                }

                ComposerView(onSend: {
                    viewModel.sendNewConversationFromHome()
                    router.currentScreen = .chat
                })
            }
            .padding(.top, 6)
        }
    }

    private var modeToggle: some View {
        HStack(spacing: 4) {
            ForEach(ConversationMode.allCases, id: \.self) { mode in
                let selected = viewModel.selectedMode == mode
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.78)) {
                        viewModel.selectedMode = mode
                    }
                } label: {
                    Text(mode.title)
                        .font(.system(size: 13.5, weight: selected ? .semibold : .medium))
                        .foregroundColor(selected ? .primary : .secondary)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(
                            selected ? Color.primary.opacity(0.11) : Color.clear,
                            in: Capsule()
                        )
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("\(mode.title) mode")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .fableGlassCapsule()
    }
}
