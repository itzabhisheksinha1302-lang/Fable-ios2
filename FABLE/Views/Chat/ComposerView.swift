import SwiftUI

/// Bottom Liquid Glass pill composer matching the hand-drawn mockup:
/// [+] | "Message Fable" | mode indicators | Send / Cancel button.
struct ComposerView: View {
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    let onSend: () -> Void

    @FocusState private var isInputFocused: Bool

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
                        .background(Color.primary.opacity(0.06), in: Circle())
                }
                .buttonStyle(FablePressStyle())
                .accessibilityLabel("Attach files, photos, or tools")

                TextField("Message Fable", text: $viewModel.draftText)
                    .font(.system(size: 15.5))
                    .focused($isInputFocused)
                    .submitLabel(.send)
                    .onSubmit {
                        if canSend && !viewModel.isCurrentConversationLoading {
                            onSend()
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
                            .background(FablePalette.blue.opacity(0.14), in: Circle())
                    }
                    .accessibilityLabel("Think harder enabled. Tap to disable.")
                }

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
                } else {
                    Button(action: onSend) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(canSend ? .white : .secondary)
                            .frame(width: 34, height: 34)
                            .background(
                                canSend ? FablePalette.blue : Color.primary.opacity(0.08),
                                in: Circle()
                            )
                    }
                    .buttonStyle(FablePressStyle())
                    .disabled(!canSend)
                    .accessibilityLabel("Send message")
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .fableGlassCapsule()
            .padding(.horizontal, 14)
            .padding(.bottom, 10)
        }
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
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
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
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .fableGlass(radius: 14)
                }
            }
            .padding(.horizontal, 16)
        }
    }
}
