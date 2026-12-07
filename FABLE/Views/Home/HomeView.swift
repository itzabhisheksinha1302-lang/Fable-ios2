import SwiftUI

/// Main Home / New Chat landing view with keyboard-safe bottom composer,
/// SF Pro typography, Liquid Glass Capsule/Circle controls, and 2-column Bento recent cards
/// matching Screenshot_20261206-190902.jpg.
struct HomeView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var voiceService: VoiceInputService

    private let bentoColumns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                Spacer(minLength: 32)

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

                // 2-column Bento Grid of recent chats (matching Screenshot_20261206-190902.jpg)
                let recent = Array(viewModel.conversations.filter { !$0.messages.isEmpty }.prefix(6))
                if !recent.isEmpty {
                    LazyVGrid(columns: bentoColumns, spacing: 12) {
                        ForEach(recent) { conv in
                            Button {
                                FableHaptics.light()
                                viewModel.selectConversation(conv.id)
                                router.navigate(to: .chat)
                            } label: {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(conv.updatedAt, style: .time)
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundColor(.secondary)

                                    Text(conv.title)
                                        .font(.system(size: 14.5, weight: .bold))
                                        .foregroundColor(.primary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)

                                    if let snippet = conv.messages.last?.content, !snippet.isEmpty {
                                        Text(snippet)
                                            .font(.system(size: 12))
                                            .foregroundColor(.secondary)
                                            .lineLimit(3)
                                            .multilineTextAlignment(.leading)
                                    }

                                    Spacer(minLength: 0)
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
                                .fableGlass(radius: 22)
                            }
                            .buttonStyle(FablePressStyle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                }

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
