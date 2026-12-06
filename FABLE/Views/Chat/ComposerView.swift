import SwiftUI

/// Bottom Liquid Glass pill composer with Capsule and Circle controls.
struct ComposerView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var voiceService: VoiceInputService
    let onSend: () -> Void

    @State private var showingVoiceTalk = false\n    @FocusState private var isInputFocused: Bool

    private var canSend: Bool {
        !viewModel.draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !viewModel.pendingAttachments.isEmpty
    }

    var body: some View {
        VStack(spacing: 8) {
            if !viewModel.pendingAttachments.isEmpty {
                pendingAttachmentsStrip
            }

            HStack(spacing: 8) {
                Button {
                    isInputFocused = false
                    withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                        router.showingAttachmentPopover.toggle()
                        router.showingChatMenuPopover = false
                    }
                } label: {
                    Image(systemName: router.showingAttachmentPopover ? "xmark" : "plus")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(.primary)
                        .frame(width: 34, height: 34)
                        .background(Color.primary.opacity(0.08), in: Circle())
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Attach files, photos, or tools")

                TextField("Message Fable", text: $viewModel.draftText)
                    .font(.system(size: 15.5))
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        if canSend && !viewModel.isCurrentConversationLoading {
                            dismissKeyboardAndSend()
                        }
                    }
                    .accessibilityLabel("Message Fable")

                if viewModel.thinkHarderEnabled {
                    Button {
                        viewModel.thinkHarderEnabled = false
                    } label: {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(FablePalette.blue)
                            .frame(width: 28, height: 28)
                            .background(FablePalette.blue.opacity(0.16), in: Circle())
                    }
                    .accessibilityLabel("Think harder enabled. Tap to disable.")
                }

                Button {
                    voiceService.toggleRecording { transcript in
                        viewModel.draftText = transcript
                    }
                    if let err = voiceService.errorMessage {
                        viewModel.bannerError = err
                    }
                } label: {
                    Image(systemName: voiceService.isRecording ? "waveform.circle.fill" : "mic")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(voiceService.isRecording ? .red : .secondary)
                        .frame(width: 30, height: 34)
                }
                .accessibilityLabel(voiceService.isRecording ? "Stop voice input" : "Voice input")

                if viewModel.isCurrentConversationLoading {
                    Button {
                        viewModel.cancelActiveGeneration()
                    } label: {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(Color.red, in: Circle())
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Cancel generation")
                } else if canSend {
                    Button(action: dismissKeyboardAndSend) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(FablePalette.blue, in: Circle())
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Send message")
                } else {
                    Button {
                        FableHaptics.light()
                        showingVoiceTalk = true
                    } label: {
                        Image(systemName: "waveform")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 34, height: 34)
                            .background(FablePalette.blue, in: Circle())
                    }
                    .buttonStyle(FablePressStyle())
                    .accessibilityLabel("Start Voice Talk")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .fableGlassCapsule()
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
        }
        .fullScreenCover(isPresented: $showingVoiceTalk) {
            VoiceTalkView()
        }
    }


    private func dismissKeyboardAndSend() {
        FableHaptics.light()
        isInputFocused = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        onSend()
    }

    private var pendingAttachmentsStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.pendingAttachments) { item in
                    HStack(spacing: 6) {
                        if item.kind == .image,
                           let thumb = ImageProcessor.thumbnail(at: viewModel.fileURL(for: item), maxPixelSize: 64) {
                            Image(uiImage: thumb)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 26, height: 26)
                                .clipShape(Circle())
                        } else {
                            Image(systemName: item.kind == .pdf ? "doc.richtext" : "doc.text")
                                .font(.system(size: 13))
                                .foregroundColor(FablePalette.blue)
                        }

                        VStack(alignment: .leading, spacing: 1) {
                            Text(item.fileName)
                                .font(.system(size: 12, weight: .medium))
                                .lineLimit(1)
                                .frame(maxWidth: 120, alignment: .leading)
                            Text(item.formattedSize)
                                .font(.system(size: 10))
                                .foregroundColor(.secondary)
                        }

                        Button {
                            viewModel.removePendingAttachment(item)
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 15))
                                .foregroundColor(.secondary)
                        }
                        .accessibilityLabel("Remove \(item.fileName)")
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .fableGlassCapsule()
                }
            }
            .padding(.horizontal, 16)
        }
    }
}
