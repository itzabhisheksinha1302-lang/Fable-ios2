import SwiftUI

/// Main Home / New Chat landing view matching the hand-drawn mockup:
/// Centered FableMark, "Morning, <Name>!", subtle grey status capsule,
/// Chat | Task segmented pill toggle, and bottom Liquid Glass composer.
struct HomeView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 24)

            VStack(spacing: 14) {
                FableMark(strokeOnly: true, lineWidth: 2.3)
                    .frame(width: 54, height: 54)
                    .accessibilityHidden(true)

                Text(viewModel.greetingText)
                    .font(.system(size: 30, weight: .medium, design: .rounded))
                    .foregroundColor(.primary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 24)

                // Subtle grey pill badge matching mockup
                Text(viewModel.homeStatusSummary)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(Color.primary.opacity(0.065), in: Capsule())
                    .accessibilityLabel("Status: \(viewModel.homeStatusSummary)")
            }

            Spacer(minLength: 24)

            // Segmented "Chat | Task" Liquid Glass pill toggle matching mockup
            modeToggle
                .padding(.bottom, 12)

            if let error = viewModel.bannerError {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundColor(.red)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 6)
            }

            ComposerView(onSend: {
                viewModel.createNewConversation(mode: viewModel.selectedMode)
                viewModel.sendDraft()
                router.currentScreen = .chat
            })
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
                            selected ? Color(uiColor: .systemBackground).opacity(0.85) : Color.clear,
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
