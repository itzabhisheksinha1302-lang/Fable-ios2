import SwiftUI

struct ChatMessage: Identifiable {
    let id = UUID()
    let text: String
    let isUser: Bool
}

struct ContentView: View {
    @State private var messages = [ChatMessage(text: "Hello. I'm FABLE. What would you like to work on?", isUser: false)]
    @State private var draft = ""
    @State private var apiKey = KeychainStore.read()
    @State private var showingSettings = false
    @State private var isLoading = false
    @State private var errorText: String?
    private let client = GeminiClient()

    var body: some View {
        NavigationView {
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("FABLE").font(.system(size: 20, weight: .bold)).tracking(1.8)
                        Text("Your thoughtful AI companion").font(.system(size: 11)).foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "slider.horizontal.3").font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.primary).frame(width: 42, height: 42).fableGlass(radius: 21)
                    }.buttonStyle(FablePressStyle())
                }.padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 14)

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 14) {
                            ForEach(messages) { message in
                                HStack {
                                    if message.isUser { Spacer(minLength: 42) }
                                    Text(message.text).font(.system(size: 15)).foregroundColor(.primary)
                                        .padding(14).frame(maxWidth: 290, alignment: .leading).fableGlass(radius: 19)
                                    if !message.isUser { Spacer(minLength: 42) }
                                }.id(message.id)
                            }
                            if isLoading { HStack { ProgressView().padding(12).fableGlass(radius: 18); Spacer() } }
                        }.padding(.horizontal, 16).padding(.vertical, 12)
                    }.onChange(of: messages.count) { _ in
                        if let last = messages.last { withAnimation(.spring()) { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
                if let errorText = errorText {
                    Text(errorText).font(.system(size: 12)).foregroundColor(.red).padding(.horizontal, 18).padding(.bottom, 6)
                }
                HStack(spacing: 10) {
                    Button(action: { showingSettings = true }) {
                        Image(systemName: "plus").font(.system(size: 17, weight: .semibold)).foregroundColor(.secondary).frame(width: 38, height: 42)
                    }
                    TextField("Message FABLE…", text: $draft).font(.system(size: 15)).disabled(isLoading)
                    Button(action: send) {
                        Image(systemName: "arrow.up").font(.system(size: 15, weight: .bold))
                            .foregroundColor(Color(uiColor: .systemBackground)).frame(width: 34, height: 34).background(Color.primary, in: Circle())
                    }.buttonStyle(FablePressStyle()).disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isLoading)
                }.padding(.horizontal, 12).padding(.vertical, 8).fableGlass(radius: 26).padding(.horizontal, 14).padding(.bottom, 12)
            }
            .background(Color(uiColor: .systemBackground).ignoresSafeArea())
            .navigationBarHidden(true)
            .sheet(isPresented: $showingSettings) { settingsSheet }
        }.navigationViewStyle(StackNavigationViewStyle())
    }

    private var settingsSheet: some View {
        NavigationView {
            Form {
                Section(header: Text("AI PROVIDER")) {
                    SecureField("Gemini API key", text: $apiKey).autocapitalization(.none).disableAutocorrection(true)
                    Button("Save API key") { KeychainStore.save(apiKey); showingSettings = false }
                }
                Section { Text("Your key is stored in the iOS Keychain on this device. API access and quotas are managed by Google.").font(.footnote).foregroundColor(.secondary) }
            }.navigationTitle("Settings").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .navigationBarTrailing) { Button("Done") { showingSettings = false } } }
        }
    }

    private func send() {
        let prompt = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty, !isLoading else { return }
        draft = ""
        messages.append(ChatMessage(text: prompt, isUser: true))
        errorText = nil
        isLoading = true
        Task {
            do {
                let answer = try await client.reply(to: prompt, apiKey: apiKey)
                await MainActor.run { messages.append(ChatMessage(text: answer, isUser: false)) }
            } catch {
                await MainActor.run { errorText = error.localizedDescription }
            }
            await MainActor.run { isLoading = false }
        }
    }
}
