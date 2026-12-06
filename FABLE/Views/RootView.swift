import SwiftUI

/// Root coordinator view presenting Splash -> Onboarding -> Main FABLE Shell
/// with Liquid Glass circular/pill top bar and routes for Home, Chat, Work,
/// Plugins, PluginDetail, Skills, Connectors, Customise, and Settings.
struct RootView: View {
    @EnvironmentObject private var settingsStore: SettingsStore
    @EnvironmentObject private var viewModel: ChatViewModel
    @EnvironmentObject private var router: AppRouter
    @EnvironmentObject private var voiceService: VoiceInputService

    @State private var showFileImporter = false
    @State private var showImagePicker = false
    @State private var imagePickerSource: UIImagePickerController.SourceType = .photoLibrary
    @State private var renameDraft = ""

    var body: some View {
        ZStack {
            if router.showingSplash {
                SplashView()
                    .transition(.opacity)
            } else if !settingsStore.settings.hasCompletedOnboarding {
                OnboardingFlowView()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                mainShell
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.28), value: router.showingSplash)
        .animation(.spring(response: 0.42, dampingFraction: 0.86), value: settingsStore.settings.hasCompletedOnboarding)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) {
                router.showingSplash = false
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.pdf, .plainText, .utf8PlainText, .json, .commaSeparatedText, .data],
            allowsMultipleSelection: true
        ) { result in
            switch result {
            case .success(let urls):
                viewModel.attachDocuments(from: urls)
            case .failure(let error):
                viewModel.bannerError = error.localizedDescription
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(sourceType: imagePickerSource) { image in
                viewModel.attachImage(image)
            }
        }
        .sheet(isPresented: $router.showingShareSheet) {
            ShareSheet(items: router.sharePayloadURL.map { [$0] } ?? [router.sharePayloadText])
        }
        .sheet(isPresented: $router.showingUploadedFilesSheet) {
            uploadedFilesSheet
        }
        .sheet(isPresented: $router.showingRenameAlert) {
            renameChatSheet
        }
    }

    private var mainShell: some View {
        ZStack(alignment: .leading) {
            FableAmbientBackground()

            ZStack(alignment: .top) {
                Group {
                    switch router.currentScreen {
                    case .home:
                        HomeView()
                    case .chat:
                        ChatView()
                    case .work:
                        WorkView()
                    case .outreach:
                        OutreachView()
                    case .mascots:
                        MascotsGridView()
                    case .mascotChat(let mascot):
                        MascotChatView(mascot: mascot)
                    case .mascotGroup(let groupId):
                        MascotGroupChatView(groupId: groupId)
                    case .plugins:
                        PluginsView()
                    case .pluginDetail(let plugin):
                        PluginDetailView(plugin: plugin)
                    case .skills:
                        SkillsView()
                    case .connectors:
                        ConnectorsView()
                    case .customise:
                        CustomiseView()
                    case .settings:
                        SettingsView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                if router.currentScreen == .home || router.currentScreen == .chat {
                    VStack(spacing: 0) {
                        topBar
                            .background(
                                LinearGradient(
                                    colors: [
                                        Color(uiColor: .systemBackground).opacity(0.92),
                                        Color(uiColor: .systemBackground).opacity(0.55),
                                        Color(uiColor: .systemBackground).opacity(0.0)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                                .ignoresSafeArea(edges: .top)
                            )
                        Spacer()
                    }
                }
            }

            if router.showingSidebar {
                Color.black.opacity(0.28)
                    .ignoresSafeArea()
                    .onTapGesture {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                            router.showingSidebar = false
                        }
                    }
                    .zIndex(10)

                SidebarView()
                    .transition(.move(edge: .leading))
                    .zIndex(11)
            }

            if router.showingAttachmentPopover {
                Color.black.opacity(0.10)
                    .ignoresSafeArea()
                    .onTapGesture { router.showingAttachmentPopover = false }
                    .zIndex(12)

                VStack {
                    Spacer()
                    HStack {
                        AttachmentPopoverView(
                            onCamera: {
                                router.showingAttachmentPopover = false
                                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                                    imagePickerSource = .camera
                                    showImagePicker = true
                                } else {
                                    viewModel.bannerError = "Camera is not available on this device."
                                }
                            },
                            onPhotos: {
                                router.showingAttachmentPopover = false
                                imagePickerSource = .photoLibrary
                                showImagePicker = true
                            },
                            onFiles: {
                                router.showingAttachmentPopover = false
                                showFileImporter = true
                            },
                            onPlugins: {
                                router.showingAttachmentPopover = false
                                router.navigate(to: .plugins)
                            },
                            onToggleThinkHarder: {
                                viewModel.thinkHarderEnabled.toggle()
                                router.showingAttachmentPopover = false
                            },
                            thinkHarderEnabled: viewModel.thinkHarderEnabled
                        )
                        .padding(.leading, 16)
                        .padding(.bottom, 74)
                        Spacer()
                    }
                }
                .transition(.scale(scale: 0.92, anchor: .bottomLeading).combined(with: .opacity))
                .zIndex(13)
            }

            if router.showingChatMenuPopover {
                Color.black.opacity(0.10)
                    .ignoresSafeArea()
                    .onTapGesture { router.showingChatMenuPopover = false }
                    .zIndex(14)

                VStack {
                    HStack {
                        Spacer()
                        ChatMenuPopoverView(
                            chatTitle: viewModel.activeConversation?.title ?? "New Chat",
                            isPinned: viewModel.activeConversation?.isPinned ?? false,
                            isLocked: viewModel.activeConversation?.isLocked ?? false,
                            onRename: {
                                router.showingChatMenuPopover = false
                                renameDraft = viewModel.activeConversation?.title ?? ""
                                router.showingRenameAlert = true
                            },
                            onShare: {
                                router.showingChatMenuPopover = false
                                if let conv = viewModel.activeConversation {
                                    router.presentShare(text: ConversationExporter.markdown(for: conv))
                                }
                            },
                            onTogglePin: {
                                viewModel.togglePinActiveConversation()
                                router.showingChatMenuPopover = false
                            },
                            onToggleLock: {
                                viewModel.toggleLockActiveConversation()
                                router.showingChatMenuPopover = false
                            },
                            onUploadedFiles: {
                                router.showingChatMenuPopover = false
                                router.showingUploadedFilesSheet = true
                            },
                            onFindInChat: {
                                router.showingChatMenuPopover = false
                                router.currentScreen = .chat
                                router.showingFindInChat = true
                            },
                            onClearHistory: {
                                viewModel.clearActiveConversationHistory()
                                router.showingChatMenuPopover = false
                            },
                            onDelete: {
                                if let id = viewModel.activeConversationId {
                                    viewModel.deleteConversation(id)
                                }
                                router.showingChatMenuPopover = false
                                router.currentScreen = .home
                            }
                        )
                        .padding(.trailing, 14)
                        .padding(.top, 56)
                    }
                    Spacer()
                }
                .transition(.scale(scale: 0.92, anchor: .topTrailing).combined(with: .opacity))
                .zIndex(15)
            }

            if router.showingHeyFableOverlay {
                HeyFableOverlayView(
                    onDismiss: {
                        withAnimation(FableMotion.bouncy) {
                            router.showingHeyFableOverlay = false
                        }
                    },
                    onShowInChat: { prompt, reply in
                        withAnimation(FableMotion.bouncy) {
                            router.showingHeyFableOverlay = false
                        }
                        viewModel.createNewConversation()
                        viewModel.draftText = prompt
                        router.navigate(to: .chat)
                        viewModel.sendDraft()
                    }
                )
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(20)
            }

            if router.showingActivitySheet,
               let msgId = router.inspectingActivityMessageId,
               let msg = viewModel.activeConversation?.messages.first(where: { $0.id == msgId }) {
                Color.black.opacity(0.22)
                    .ignoresSafeArea()
                    .onTapGesture { router.showingActivitySheet = false }
                    .zIndex(16)

                VStack {
                    Spacer()
                    ActivitySheetView(message: msg) {
                        router.showingActivitySheet = false
                    }
                    .padding(.horizontal, 12)
                    .padding(.bottom, 10)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(17)
            }
        }
        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: router.showingSidebar)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: router.showingAttachmentPopover)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: router.showingChatMenuPopover)
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: router.showingActivitySheet)
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button {
                router.closeAllPopovers()
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    router.showingSidebar = true
                }
            } label: {
                FableMenuIcon()
                    .frame(width: 42, height: 42)
                    .fableGlassCircle()
            }
            .buttonStyle(FablePressStyle())
            .accessibilityLabel("Open navigation sidebar")

            Spacer(minLength: 4)

            Button {
                if router.currentScreen == .home {
                    FableHaptics.light()
                    withAnimation(FableMotion.bouncy) {
                        router.showingHeyFableOverlay = true
                    }
                } else if viewModel.activeConversation != nil {
                    router.currentScreen = .chat
                }
            } label: {
                VStack(spacing: 0) {
                    Text(router.currentScreen == .chat
                         ? (viewModel.activeConversation?.title ?? "Fable AI")
                         : "Fable AI")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    if router.currentScreen == .chat {
                        Text("Fable AI")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.horizontal, 18)
                .frame(height: 40)
                .frame(maxWidth: 185)
                .fableGlassCapsule()
            }
            .buttonStyle(FablePressStyle())
            .accessibilityLabel("Current conversation header")

            Spacer(minLength: 4)

            HStack(spacing: 2) {
                if router.currentScreen == .home {
                    Button {
                        FableHaptics.light()
                        if voiceService.isListeningForWakeWord {
                            voiceService.stopWakeWordListening()
                        } else {
                            voiceService.startWakeWordListening {
                                withAnimation(FableMotion.bouncy) {
                                    router.showingHeyFableOverlay = true
                                }
                            }
                        }
                    } label: {
                        Image(systemName: voiceService.isListeningForWakeWord ? "ear.fill" : "ear")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(voiceService.isListeningForWakeWord ? FablePalette.blue : .primary)
                            .frame(width: 34, height: 40)
                    }
                    .accessibilityLabel("Toggle Hey Fable wake word")

                    Button {
                        viewModel.createNewConversation(temporary: true)
                        router.navigate(to: .chat)
                    } label: {
                        Image(systemName: "eye.slash")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(.primary)
                            .frame(width: 34, height: 40)
                    }
                    .accessibilityLabel("Start temporary chat")
                }

                Button {
                    viewModel.createNewConversation()
                    router.navigate(to: .chat)
                } label: {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 36, height: 40)
                }
                .accessibilityLabel("New chat")

                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        router.showingChatMenuPopover.toggle()
                        router.showingAttachmentPopover = false
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(.primary)
                        .frame(width: 32, height: 40)
                }
                .accessibilityLabel("Chat options menu")
            }
            .padding(.horizontal, 4)
            .fableGlassCapsule()
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var uploadedFilesSheet: some View {
        NavigationView {
            let files = viewModel.activeConversation?.allAttachments ?? []
            List {
                if files.isEmpty {
                    Text("No files have been attached to this conversation yet.")
                        .foregroundColor(.secondary)
                } else {
                    ForEach(files) { att in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(att.fileName)
                                .font(.system(size: 15, weight: .semibold))
                            Text("\(att.kind.rawValue.uppercased()) · \(att.formattedSize)")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            if let note = att.extractionNote {
                                Text(note)
                                    .font(.system(size: 12))
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
            .navigationTitle("Uploaded Files")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { router.showingUploadedFilesSheet = false }
                }
            }
        }
    }

    private var renameChatSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("Conversation Title")) {
                    TextField("Chat name", text: $renameDraft)
                }
            }
            .navigationTitle("Rename Chat")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { router.showingRenameAlert = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        viewModel.renameActiveConversation(to: renameDraft)
                        router.showingRenameAlert = false
                    }
                    .disabled(renameDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
