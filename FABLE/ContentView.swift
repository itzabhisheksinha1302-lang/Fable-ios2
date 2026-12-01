import SwiftUI
import UIKit
import UniformTypeIdentifiers

private enum FableTab: String, CaseIterable {
    case home = "Home"
    case chat = "Chat"
    case work = "Work"
    case settings = "Settings"

    var symbol: String {
        switch self {
        case .home: return "house"
        case .chat: return "bubble.left.and.bubble.right"
        case .work: return "square.grid.2x2"
        case .settings: return "gearshape"
        }
    }
}

struct ChatMessage: Identifiable, Codable {
    let id: UUID
    let text: String
    let isUser: Bool

    init(id: UUID = UUID(), text: String, isUser: Bool) {
        self.id = id
        self.text = text
        self.isUser = isUser
    }
}

private enum ChatStore {
    private static let storageKey = "fable.chat.messages.v1"

    static func load() -> [ChatMessage] {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let saved = try? JSONDecoder().decode([ChatMessage].self, from: data) else {
            return [ChatMessage(text: "Hello. I'm FABLE. What would you like to work on?", isUser: false)]
        }
        return saved
    }

    static func save(_ messages: [ChatMessage]) {
        guard let data = try? JSONEncoder().encode(messages) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }
}

struct ContentView: View {
    @State private var selectedTab: FableTab = .home
    @State private var messages = ChatStore.load()
    @State private var draft = ""
    @State private var showingSidebar = false
    @State private var showingAttachments = false
    @State private var showingChatMenu = false
    @State private var showingActivity = false
    @State private var isLoading = false
    @State private var errorText: String?
    @State private var chatTitle = "FABLE"
    @State private var activityStarted = Date()
    @State private var showFileImporter = false
    @State private var showImagePicker = false
    @State private var imagePickerSource: UIImagePickerController.SourceType = .photoLibrary
    private let client = FableAIClient()

    var body: some View {
        ZStack(alignment: .leading) {
            VStack(spacing: 0) {
                topBar
                Group {
                    switch selectedTab {
                    case .home: homeScreen
                    case .chat: chatScreen
                    case .work: workScreen
                    case .settings: settingsScreen
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())

            if showingSidebar {
                Color.black.opacity(0.22).ignoresSafeArea()
                    .onTapGesture { withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) { showingSidebar = false } }
                sidebar
                    .transition(.move(edge: .leading))
                    .zIndex(2)
            }

            if showingAttachments {
                Color.black.opacity(0.16).ignoresSafeArea()
                    .onTapGesture { closeOverlays() }
                    .zIndex(3)
                VStack {
                    Spacer()
                    attachmentPanel
                        .padding(.horizontal, 18)
                        .padding(.bottom, 12)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(4)
            }

            if showingActivity {
                Color.black.opacity(0.18).ignoresSafeArea()
                    .onTapGesture { withAnimation(.spring()) { showingActivity = false } }
                    .zIndex(5)
                VStack {
                    Spacer()
                    activityPanel
                        .padding(.horizontal, 14)
                        .padding(.bottom, 12)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(6)
            }

            if showingChatMenu {
                Color.black.opacity(0.12).ignoresSafeArea()
                    .onTapGesture { showingChatMenu = false }
                    .zIndex(7)
                VStack {
                    HStack {
                        Spacer()
                        chatMenu
                            .frame(width: 230)
                            .padding(.trailing, 14)
                            .padding(.top, 58)
                    }
                    Spacer()
                }
                .zIndex(8)
            }
        }
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item], allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls):
                let names = urls.map { $0.lastPathComponent }.joined(separator: ", ")
                messages.append(ChatMessage(text: "Files selected: " + names, isUser: true))
            case .failure(let error):
                errorText = error.localizedDescription
            }
        }
        .sheet(isPresented: $showImagePicker) {
            ImagePicker(sourceType: imagePickerSource) { image in
                messages.append(ChatMessage(text: "Image selected (\(Int(image.size.width)) × \(Int(image.size.height))). Image understanding will be connected in a later build.", isUser: true))
            }
        }
        .preferredColorScheme(nil)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: showingSidebar)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: showingAttachments)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: showingActivity)
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: showingChatMenu)
        .onChange(of: messages.count) { _ in ChatStore.save(messages) }
    }

    private var topBar: some View {
        HStack(spacing: 10) {
            Button { showingSidebar.toggle() } label: {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(width: 42, height: 42)
                    .fableGlass(radius: 21)
            }
            .buttonStyle(FablePressStyle())

            Spacer(minLength: 4)

            Button {
                selectedTab = .chat
            } label: {
                HStack(spacing: 7) {
                    Text(chatTitle).font(.system(size: 14, weight: .semibold))
                    Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundColor(.secondary)
                }
                .foregroundColor(.primary)
                .padding(.horizontal, 15)
                .frame(height: 38)
                .fableGlass(radius: 20)
            }
            .buttonStyle(FablePressStyle())

            Spacer(minLength: 4)

            Button {
                if selectedTab == .chat { showingChatMenu.toggle() }
                else { selectedTab = .settings }
            } label: {
                Image(systemName: selectedTab == .chat ? "square.and.pencil" : "ellipsis")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(width: 42, height: 42)
                    .fableGlass(radius: 21)
            }
            .buttonStyle(FablePressStyle())
        }
        .padding(.horizontal, 16)
        .padding(.top, 7)
        .padding(.bottom, 12)
    }

    private var homeScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 22) {
                VStack(spacing: 12) {
                    FableMark().frame(width: 48, height: 48)
                    Text(greeting)
                        .font(.system(size: 27, weight: .medium, design: .rounded))
                        .multilineTextAlignment(.center)
                    Text("What would you like to make happen?")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                .padding(.top, 42)
                .padding(.bottom, 8)

                Button {
                    selectedTab = .chat
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "plus").font(.system(size: 17, weight: .medium))
                        Text("Start a conversation").font(.system(size: 15, weight: .medium))
                        Spacer()
                        Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .medium)).foregroundColor(.secondary)
                    }
                    .foregroundColor(.primary)
                    .padding(17)
                    .fableGlass(radius: 22)
                }
                .buttonStyle(FablePressStyle())

                HStack {
                    Text("QUICK ACCESS").font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundColor(.secondary)
                    Spacer()
                    Text("Your tools").font(.system(size: 11)).foregroundColor(Color.secondary.opacity(0.55))
                }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    quickCard("Camera", symbol: "camera", tint: .orange) { showAttachment("Camera") }
                    quickCard("Photos", symbol: "photo", tint: .pink) { showAttachment("Photos") }
                    quickCard("Files", symbol: "doc", tint: .blue) { showAttachment("Files") }
                    quickCard("Plugins", symbol: "puzzlepiece.extension", tint: .purple) { showAttachment("Plugins") }
                    quickCard("Think Harder", symbol: "brain.head.profile", tint: .indigo) { selectedTab = .chat; draft = "Think carefully and give me a thorough answer: " }
                    quickCard("Work", symbol: "square.grid.2x2", tint: .teal) { selectedTab = .work }
                }

                HStack(spacing: 9) {
                    Image(systemName: "paperplane").foregroundColor(.secondary)
                    Text("0 emails sent").font(.system(size: 12, weight: .medium))
                    Spacer()
                    Text("Ready when you are").font(.system(size: 11)).foregroundColor(Color.secondary.opacity(0.55))
                }
                .padding(14)
                .fableGlass(radius: 18)
                .padding(.top, 2)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 28)
        }
    }

    private func quickCard(_ title: String, symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 15) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundColor(tint)
                    .frame(width: 37, height: 37)
                    .background(tint.opacity(0.10), in: Circle())
                Text(title).font(.system(size: 14, weight: .medium)).foregroundColor(.primary)
                HStack { Spacer(); Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .medium)).foregroundColor(Color.secondary.opacity(0.55)) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 104, alignment: .leading)
            .fableGlass(radius: 20)
        }
        .buttonStyle(FablePressStyle())
    }

    private var chatScreen: some View {
        VStack(spacing: 0) {
            if isLoading {
                Button { showingActivity = true } label: {
                    HStack(spacing: 9) {
                        ActivityGlyph()
                        Text("Articulating").font(.system(size: 13, weight: .medium))
                        Text("·").foregroundColor(Color.secondary.opacity(0.55))
                        Text("Tap to view activity").font(.system(size: 11)).foregroundColor(.secondary)
                        Spacer()
                        Image(systemName: "chevron.up").font(.system(size: 10, weight: .semibold)).foregroundColor(.secondary)
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
                    .fableGlass(radius: 18)
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 16)
                .padding(.bottom, 8)
            }

            ScrollViewReader { proxy in
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 18) {
                        ForEach(messages) { message in
                            messageBubble(message)
                                .id(message.id)
                        }
                        if isLoading {
                            HStack {
                                ActivityGlyph()
                                Text("Thinking…").font(.system(size: 13)).foregroundColor(.secondary)
                                Spacer()
                            }
                            .padding(.horizontal, 5)
                        }
                    }
                    .padding(.horizontal, 17)
                    .padding(.top, 16)
                    .padding(.bottom, 18)
                }
                .onChange(of: messages.count) { _ in
                    if let last = messages.last {
                        withAnimation(.spring()) { proxy.scrollTo(last.id, anchor: .bottom) }
                    }
                }
            }

            if let errorText = errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundColor(.red)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 7)
            }

            composer
        }
    }

    private func messageBubble(_ message: ChatMessage) -> some View {
        HStack {
            if message.isUser { Spacer(minLength: 42) }
            Text(message.text)
                .font(.system(size: 15))
                .foregroundColor(.primary)
                .lineSpacing(4)
                .padding(14)
                .frame(maxWidth: 300, alignment: .leading)
                .background(message.isUser ? Color.primary.opacity(0.055) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 19, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 19, style: .continuous)
                    .stroke(Color.primary.opacity(message.isUser ? 0.06 : 0.035), lineWidth: 1))
                .fableGlass(radius: 19)
            if !message.isUser { Spacer(minLength: 32) }
        }
    }

    private var composer: some View {
        HStack(spacing: 9) {
            Button { showingAttachments = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(width: 34, height: 38)
            }
            TextField("Message FABLE…", text: $draft)
                .font(.system(size: 15))
                .disabled(isLoading)
                .submitLabel(.send)
                .onSubmit(send)
            Button { } label: {
                Image(systemName: "mic")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .frame(width: 30, height: 36)
            }
            Button(action: send) {
                Image(systemName: isLoading ? "ellipsis" : "arrow.up")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(Color(uiColor: .systemBackground))
                    .frame(width: 34, height: 34)
                    .background(Color.primary, in: Circle())
            }
            .buttonStyle(FablePressStyle())
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
            .opacity(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading ? 0.45 : 1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .fableGlass(radius: 25)
        .padding(.horizontal, 14)
        .padding(.top, 7)
        .padding(.bottom, 10)
    }

    private var attachmentPanel: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Add to FABLE").font(.system(size: 14, weight: .semibold))
                Spacer()
                Button { closeOverlays() } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                        .frame(width: 27, height: 27).background(Color.primary.opacity(0.06), in: Circle())
                }
            }
            .padding(.horizontal, 15)
            .padding(.top, 14)
            .padding(.bottom, 6)

            attachmentRow("Camera", subtitle: "Capture a new image", symbol: "camera", tint: .orange) { imagePickerSource = .camera; showImagePicker = UIImagePickerController.isSourceTypeAvailable(.camera); if !UIImagePickerController.isSourceTypeAvailable(.camera) { errorText = "Camera is not available on this device." }; closeOverlays() }
            attachmentRow("Photos", subtitle: "Choose from your library", symbol: "photo", tint: .pink) { imagePickerSource = .photoLibrary; showImagePicker = true; closeOverlays() }
            attachmentRow("Files", subtitle: "Attach a document or PDF", symbol: "doc", tint: .blue) { showFileImporter = true; closeOverlays() }
            attachmentRow("Plugins", subtitle: "Connect tools and services", symbol: "puzzlepiece.extension", tint: .purple) { messages.append(ChatMessage(text: "Plugin connections are not configured in this build yet.", isUser: false)); closeOverlays() }
            attachmentRow("Think Harder", subtitle: "Use deeper reasoning", symbol: "brain.head.profile", tint: .indigo) { draft = "Think carefully and give me a thorough answer: " + draft; closeOverlays() }
            Text("Some tools require additional permissions or setup.")
                .font(.system(size: 10))
                .foregroundColor(Color.secondary.opacity(0.55))
                .padding(.horizontal, 16)
                .padding(.top, 5)
                .padding(.bottom, 13)
        }
        .fableGlass(radius: 27)
    }

    private func attachmentRow(_ title: String, subtitle: String, symbol: String, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundColor(tint)
                    .frame(width: 37, height: 37)
                    .background(tint.opacity(0.10), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .medium)).foregroundColor(.primary)
                    Text(subtitle).font(.system(size: 11)).foregroundColor(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundColor(Color.secondary.opacity(0.55))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(FablePressStyle())
    }

    private var activityPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("FABLE activity").font(.system(size: 16, weight: .semibold))
                    Text(isLoading ? "Working on your request" : "Recent activity")
                        .font(.system(size: 11)).foregroundColor(.secondary)
                }
                Spacer()
                Button { withAnimation(.spring()) { showingActivity = false } } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                        .frame(width: 28, height: 28).background(Color.primary.opacity(0.06), in: Circle())
                }
            }
            activityLine("Request received", detail: "Your message is ready", symbol: "checkmark.circle.fill", done: true)
            activityLine("Thinking", detail: isLoading ? "Generating a response…" : "Waiting for your next message", symbol: "brain.head.profile", done: !isLoading)
            activityLine("Completing response", detail: isLoading ? "This panel updates while FABLE works" : "No task running", symbol: "text.alignleft", done: !isLoading)
            Divider().opacity(0.35)
            HStack {
                Text("Elapsed time").font(.system(size: 12)).foregroundColor(.secondary)
                Spacer()
                Text(isLoading ? "In progress" : "—").font(.system(size: 12, weight: .medium)).monospacedDigit()
            }
        }
        .padding(17)
        .fableGlass(radius: 25)
    }

    private func activityLine(_ title: String, detail: String, symbol: String, done: Bool) -> some View {
        HStack(spacing: 11) {
            Image(systemName: symbol)
                .font(.system(size: 16))
                .foregroundColor(done ? .secondary : .indigo)
                .frame(width: 30, height: 30)
                .background(Color.primary.opacity(0.045), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(detail).font(.system(size: 11)).foregroundColor(.secondary)
            }
            Spacer()
            if done { Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundColor(.secondary) }
            else { ActivityGlyph() }
        }
    }

    private var chatMenu: some View {
        VStack(alignment: .leading, spacing: 2) {
            menuRow("Share", symbol: "square.and.arrow.up") { showingChatMenu = false }
            menuRow("Pin chat", symbol: "pin") { showingChatMenu = false }
            menuRow("Lock chat", symbol: "lock") { showingChatMenu = false }
            menuRow("Find in chat", symbol: "magnifyingglass") { showingChatMenu = false }
            menuRow("Delete chat", symbol: "trash", destructive: true) {
                messages = []
                showingChatMenu = false
            }
        }
        .padding(9)
        .fableGlass(radius: 20)
    }

    private func menuRow(_ title: String, symbol: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: symbol).frame(width: 18)
                Text(title).font(.system(size: 13, weight: .medium))
                Spacer()
            }
            .foregroundColor(destructive ? .red : .primary)
            .padding(.horizontal, 9)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(FablePressStyle())
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                FableMark().frame(width: 28, height: 28)
                Text("FABLE").font(.system(size: 18, weight: .bold)).tracking(1.4)
                Spacer()
                Button { withAnimation(.spring()) { showingSidebar = false } } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                        .frame(width: 28, height: 28).background(Color.primary.opacity(0.06), in: Circle())
                }
            }
            .padding(.horizontal, 17)
            .padding(.top, 18)
            .padding(.bottom, 22)

            ForEach([FableTab.home, .chat, .work, .settings], id: \.self) { tab in
                Button {
                    selectedTab = tab
                    withAnimation(.spring()) { showingSidebar = false }
                } label: {
                    HStack(spacing: 13) {
                        Image(systemName: tab.symbol).font(.system(size: 16, weight: .medium)).frame(width: 22)
                        Text(tab.rawValue).font(.system(size: 14, weight: .medium))
                        Spacer()
                        if selectedTab == tab { Circle().fill(Color.primary).frame(width: 5, height: 5) }
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 13)
                    .background(selectedTab == tab ? Color.primary.opacity(0.055) : Color.clear, in: RoundedRectangle(cornerRadius: 14))
                }
                .buttonStyle(FablePressStyle())
                .padding(.horizontal, 10)
            }

            Divider().padding(.vertical, 18).opacity(0.4)
            Text("RECENT CHATS").font(.system(size: 10, weight: .bold)).tracking(1.3).foregroundColor(.secondary).padding(.horizontal, 17).padding(.bottom, 10)
            Button {
                selectedTab = .chat
                withAnimation(.spring()) { showingSidebar = false }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "bubble.left").font(.system(size: 13)).foregroundColor(.secondary)
                    Text(chatTitle).font(.system(size: 13)).foregroundColor(.primary)
                    Spacer()
                }.padding(.horizontal, 17).padding(.vertical, 10)
            }
            Spacer()
            HStack {
                Text("FABLE").font(.system(size: 10, weight: .semibold)).tracking(1.2)
                Spacer()
                Text("iOS").font(.system(size: 10)).foregroundColor(Color.secondary.opacity(0.55))
            }
            .foregroundColor(.secondary)
            .padding(18)
        }
        .frame(width: min(UIScreen.main.bounds.width * 0.78, 310))
        .background(Color(uiColor: .systemBackground))
        .fableGlass(radius: 0)
        .ignoresSafeArea()
    }

    private var workScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Your workspace").font(.system(size: 26, weight: .medium, design: .rounded))
                    Text("A place for ideas, files and projects.").font(.system(size: 13)).foregroundColor(.secondary)
                }
                .padding(.top, 25)

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Image(systemName: "folder").foregroundColor(.secondary)
                        Text("Recent work").font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text("0 items").font(.system(size: 11)).foregroundColor(Color.secondary.opacity(0.55))
                    }
                    Text("Your work will appear here when you create or save something with FABLE.")
                        .font(.system(size: 13)).foregroundColor(.secondary).lineSpacing(3)
                        .padding(.vertical, 16)
                }
                .padding(17)
                .fableGlass(radius: 21)

                Text("CREATE").font(.system(size: 10, weight: .bold)).tracking(1.4).foregroundColor(.secondary)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    quickCard("Document", symbol: "doc.text", tint: .blue) { startWork("Help me create a document.") }
                    quickCard("Research", symbol: "globe", tint: .teal) { startWork("Help me research a topic.") }
                    quickCard("Ideas", symbol: "lightbulb", tint: .orange) { startWork("Help me brainstorm ideas.") }
                    quickCard("Images", symbol: "photo", tint: .purple) { startWork("Help me plan an image.") }
                }
                Text("Creation and file export capabilities will be added in upcoming builds.")
                    .font(.system(size: 11)).foregroundColor(Color.secondary.opacity(0.55))
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 28)
        }
    }

    private var settingsScreen: some View {
        Form {
            Section(header: Text("AI PROVIDER")) {
                Text("FABLE AI service")
                Text("AI replies connect to FABLE’s hosted model when the service is configured.").font(.footnote).foregroundColor(.secondary)
            }
            Section(header: Text("ABOUT FABLE")) {
                HStack { Text("Interface"); Spacer(); Text("Liquid Glass").foregroundColor(.secondary) }
                HStack { Text("Minimum iOS"); Spacer(); Text("15.0").foregroundColor(.secondary) }
                HStack { Text("Typography"); Spacer(); Text("SF Pro").foregroundColor(.secondary) }
            }
            Section {
                Text("FABLE keeps your interface available offline. AI replies require an internet connection.")
                    .font(.footnote).foregroundColor(.secondary)
            }
        }
        .background(Color(uiColor: .systemBackground))
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        if hour < 12 { return "Morning, Abhishek!" }
        if hour < 17 { return "Good afternoon, Abhishek!" }
        return "Good evening, Abhishek!"
    }

    private func showAttachment(_ item: String) {
        selectedTab = .chat
        showingAttachments = true
    }

    private func startWork(_ prompt: String) {
        selectedTab = .chat
        draft = prompt
    }

    private func closeOverlays() {
        showingAttachments = false
        showingActivity = false
        showingChatMenu = false
    }

    private func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isLoading else { return }
        draft = ""
        messages.append(ChatMessage(text: prompt, isUser: true))
        errorText = nil
        isLoading = true
        activityStarted = Date()
        Task {
            do {
                let history = messages.dropLast().map {
                    FablePromptMessage(role: $0.isUser ? "user" : "assistant", content: $0.text)
                }
                let answer = try await client.reply(to: prompt, conversation: Array(history.suffix(20)))
                await MainActor.run { messages.append(ChatMessage(text: answer, isUser: false)) }
            } catch {
                await MainActor.run { errorText = error.localizedDescription }
            }
            await MainActor.run { isLoading = false }
        }
    }
}

private struct FableMark: View {
    var body: some View {
        ZStack {
            Image(systemName: "wind")
                .font(.system(size: 31, weight: .light))
                .rotationEffect(.degrees(-22))
                .foregroundColor(.primary)
        }
    }
}

private struct ActivityGlyph: View {
    @State private var animate = false
    var body: some View {
        HStack(spacing: 3) {
            ForEach(0..<3, id: \.self) { index in
                Circle()
                    .fill(Color.primary.opacity(animate ? 0.85 : 0.28))
                    .frame(width: 5, height: 5)
                    .scaleEffect(animate ? 1 : 0.72)
                    .animation(Animation.easeInOut(duration: 0.65).repeatForever().delay(Double(index) * 0.14), value: animate)
            }
        }
        .frame(width: 24, height: 20)
        .onAppear { animate = true }
    }
}


private struct ImagePicker: UIViewControllerRepresentable {
    let sourceType: UIImagePickerController.SourceType
    let onImagePicked: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onImagePicked: onImagePicked) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onImagePicked: (UIImage) -> Void
        init(onImagePicked: @escaping (UIImage) -> Void) { self.onImagePicked = onImagePicked }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { onImagePicked(image) }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
