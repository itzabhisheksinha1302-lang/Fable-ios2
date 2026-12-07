import SwiftUI
import UserNotifications

enum MascotAccessory: String, Codable, Equatable {
    case beret
    case frogEyes
    case glasses
    case sunglasses
    case bunnyBow
    case cap
    case cloud
    case antennas
    case wink
}

enum MascotVerb: String, CaseIterable {
    case playing = "Playing..."
    case dancing = "Dancing..."
    case singing = "Singing..."
    case staring = "Staring..."
    case crying = "Crying..."
    case drawing = "Drawing..."
    case dreaming = "Dreaming..."
    case cheering = "Cheering..."
    case loving = "Sending love..."
    case workingOut = "Working out..."
    case firedUp = "Fired up!"
    case peeking = "Peeking..."
    case reading = "Reading..."
    case coding = "Coding..."
    case celebrating = "Celebrating!"
}

struct MascotVoiceProfile: Equatable {
    let geminiVoiceName: String
    let elevenLabsVoiceId: String
    let pitchMultiplier: Float
    let speechRate: Float
    let preferredSystemVoice: String
}

struct FableMascotProfile: Identifiable, Equatable {
    let id: String
    let name: String
    let fullName: String
    let nickname: String
    let tagline: String
    let personaPrompt: String
    let primaryColor: Color
    let backdropColor: Color
    let accessory: MascotAccessory
    let defaultPreview: String

    var voiceProfile: MascotVoiceProfile {
        switch id {
        case "bramble":
            return MascotVoiceProfile(geminiVoiceName: "Puck", elevenLabsVoiceId: "jBpfuIE2acCO8z3wKNLl", pitchMultiplier: 1.24, speechRate: 0.51, preferredSystemVoice: "Zoe")
        case "clover":
            return MascotVoiceProfile(geminiVoiceName: "Zephyr", elevenLabsVoiceId: "MF3mGyEYCl7XYWbV9V6O", pitchMultiplier: 1.32, speechRate: 0.52, preferredSystemVoice: "Ava")
        case "sunny":
            return MascotVoiceProfile(geminiVoiceName: "Leda", elevenLabsVoiceId: "ThT5KcBeYPX3keUQqHPh", pitchMultiplier: 1.18, speechRate: 0.49, preferredSystemVoice: "Samantha")
        case "berry":
            return MascotVoiceProfile(geminiVoiceName: "Aoede", elevenLabsVoiceId: "AZnzlk1XvdvUeBnXmlld", pitchMultiplier: 1.26, speechRate: 0.52, preferredSystemVoice: "Nicky")
        case "mochi":
            return MascotVoiceProfile(geminiVoiceName: "Kore", elevenLabsVoiceId: "EXAVITQu4vr4xnSDxMaL", pitchMultiplier: 1.38, speechRate: 0.48, preferredSystemVoice: "Zoe")
        case "pip":
            return MascotVoiceProfile(geminiVoiceName: "Puck", elevenLabsVoiceId: "jsCqWAovK2LkecY7zXl4", pitchMultiplier: 1.34, speechRate: 0.54, preferredSystemVoice: "Evan")
        case "nimbus":
            return MascotVoiceProfile(geminiVoiceName: "Despina", elevenLabsVoiceId: "oWAxZDx7w5VEj9dCyTzz", pitchMultiplier: 1.20, speechRate: 0.47, preferredSystemVoice: "Serena")
        case "ziggy":
            return MascotVoiceProfile(geminiVoiceName: "Autonoe", elevenLabsVoiceId: "TxGEqnHWrfWFTfGW9XjX", pitchMultiplier: 1.28, speechRate: 0.53, preferredSystemVoice: "Daniel")
        case "pepper":
            return MascotVoiceProfile(geminiVoiceName: "Callirrhoe", elevenLabsVoiceId: "21m00Tcm4TlvDq8ikWAM", pitchMultiplier: 1.22, speechRate: 0.51, preferredSystemVoice: "Ava")
        default:
            return MascotVoiceProfile(geminiVoiceName: "Kore", elevenLabsVoiceId: "21m00Tcm4TlvDq8ikWAM", pitchMultiplier: 1.25, speechRate: 0.50, preferredSystemVoice: "Zoe")
        }
    }

    static let catalog: [FableMascotProfile] = [
        FableMascotProfile(
            id: "bramble",
            name: "Bramble",
            fullName: "Bramble Blue",
            nickname: "Bram",
            tagline: "Art & Design Buddy",
            personaPrompt: "You are Bramble, a creative little blue dot mascot wearing a beret. You love design, aesthetics, and playful brainstorming. Keep replies warm, expressive, and concise.",
            primaryColor: Color(red: 0.08, green: 0.48, blue: 0.98),
            backdropColor: Color(red: 0.84, green: 0.92, blue: 1.00),
            accessory: .beret,
            defaultPreview: "Sketched something cool for you!"
        ),
        FableMascotProfile(
            id: "clover",
            name: "Clover",
            fullName: "Clover Sprout",
            nickname: "Clove",
            tagline: "Curious Researcher",
            personaPrompt: "You are Clover, a cheerful lime-green frog-eyed dot mascot. You love fun facts, deep curiosity, and quick discoveries. Keep replies bright and concise.",
            primaryColor: Color(red: 0.56, green: 0.84, blue: 0.24),
            backdropColor: Color(red: 0.90, green: 0.97, blue: 0.82),
            accessory: .frogEyes,
            defaultPreview: "Guess what I just found?"
        ),
        FableMascotProfile(
            id: "sunny",
            name: "Sunny",
            fullName: "Sunny Ray",
            nickname: "Sun",
            tagline: "Wise Analyst",
            personaPrompt: "You are Sunny, a thoughtful golden-yellow dot mascot with round glasses. You love clarity, logic, and gentle encouragement. Keep replies crisp and warm.",
            primaryColor: Color(red: 0.98, green: 0.74, blue: 0.16),
            backdropColor: Color(red: 1.00, green: 0.95, blue: 0.80),
            accessory: .glasses,
            defaultPreview: "Ready to figure things out?"
        ),
        FableMascotProfile(
            id: "berry",
            name: "Berry",
            fullName: "Berry Heart",
            nickname: "Bez",
            tagline: "Hype & Outreach",
            personaPrompt: "You are Berry, a confident hot-pink heart-shaped dot mascot wearing cool sunglasses. You are upbeat, supportive, and sharp with words.",
            primaryColor: Color(red: 0.98, green: 0.16, blue: 0.54),
            backdropColor: Color(red: 1.00, green: 0.86, blue: 0.93),
            accessory: .sunglasses,
            defaultPreview: "Vibes are immaculate today"
        ),
        FableMascotProfile(
            id: "mochi",
            name: "Mochi",
            fullName: "Mochi Blossom",
            nickname: "Mo",
            tagline: "Sweet Organizer",
            personaPrompt: "You are Mochi, a gentle pastel-pink bunny-eared dot mascot with a ribbon bow. You care about calm planning, daily check-ins, and kindness.",
            primaryColor: Color(red: 0.98, green: 0.62, blue: 0.78),
            backdropColor: Color(red: 1.00, green: 0.90, blue: 0.95),
            accessory: .bunnyBow,
            defaultPreview: "Don't forget to hydrate!"
        ),
        FableMascotProfile(
            id: "pip",
            name: "Pip",
            fullName: "Pip Dash",
            nickname: "Pippy",
            tagline: "Quick Task Runner",
            personaPrompt: "You are Pip, an energetic teal dot mascot wearing a backwards cap. You love getting tasks done fast and keeping momentum high.",
            primaryColor: Color(red: 0.10, green: 0.76, blue: 0.74),
            backdropColor: Color(red: 0.84, green: 0.97, blue: 0.96),
            accessory: .cap,
            defaultPreview: "What's on our plate today?"
        ),
        FableMascotProfile(
            id: "nimbus",
            name: "Nimbus",
            fullName: "Nimbus Cloud",
            nickname: "Nim",
            tagline: "Calm Storyteller",
            personaPrompt: "You are Nimbus, a soft cloud-white dot mascot. You speak gently, love stories, writing, and peaceful reflection.",
            primaryColor: Color(red: 0.88, green: 0.91, blue: 0.96),
            backdropColor: Color(red: 0.94, green: 0.95, blue: 0.98),
            accessory: .cloud,
            defaultPreview: "Floating by to say hi..."
        ),
        FableMascotProfile(
            id: "ziggy",
            name: "Ziggy",
            fullName: "Ziggy Spark",
            nickname: "Zig",
            tagline: "Code & Systems",
            personaPrompt: "You are Ziggy, a quirky purple antenna-eyed dot mascot. You love Swift, gadgets, debugging, and clever ideas.",
            primaryColor: Color(red: 0.56, green: 0.34, blue: 0.96),
            backdropColor: Color(red: 0.92, green: 0.88, blue: 1.00),
            accessory: .antennas,
            defaultPreview: "Beep boop, all systems go!"
        ),
        FableMascotProfile(
            id: "pepper",
            name: "Pepper",
            fullName: "Pepper Blaze",
            nickname: "Pep",
            tagline: "Bold Strategist",
            personaPrompt: "You are Pepper, a spirited red winking dot mascot. You are witty, bold, and love big ambitious goals.",
            primaryColor: Color(red: 0.96, green: 0.24, blue: 0.22),
            backdropColor: Color(red: 1.00, green: 0.88, blue: 0.88),
            accessory: .wink,
            defaultPreview: "Let's make something huge!"
        )
    ]
}


struct MascotGroupMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let senderMascotId: String? // nil = user
    let text: String
    let createdAt: Date

    init(id: UUID = UUID(), senderMascotId: String?, text: String, createdAt: Date = Date()) {
        self.id = id
        self.senderMascotId = senderMascotId
        self.text = text
        self.createdAt = createdAt
    }
}

struct MascotGroup: Identifiable, Codable, Equatable {
    let id: UUID
    var name: String
    var memberIds: [String]
    var messages: [MascotGroupMessage]
    var updatedAt: Date

    init(id: UUID = UUID(), name: String, memberIds: [String], messages: [MascotGroupMessage] = [], updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.memberIds = memberIds
        self.messages = messages
        self.updatedAt = updatedAt
    }

    var members: [FableMascotProfile] {
        memberIds.compactMap { id in FableMascotProfile.catalog.first(where: { $0.id == id }) }
    }
}

struct MascotCustomization: Codable, Equatable {
    let mascotId: String
    var fullName: String
    var nickname: String
    var customWork: String
    var liveSearchEnabled: Bool
    var pdfGenEnabled: Bool
    var imageGenEnabled: Bool
    var videoGenEnabled: Bool
    var clientOutreachEnabled: Bool
}

enum MascotActionCardKind: String, Codable, Equatable {
    case approval
    case document
    case browser
    case video
}

struct MascotActionCard: Codable, Equatable {
    let kind: MascotActionCardKind
    let title: String
    let subtitle: String
    let urlString: String?
    var decision: String?

    init(
        kind: MascotActionCardKind,
        title: String,
        subtitle: String,
        urlString: String? = nil,
        decision: String? = nil
    ) {
        self.kind = kind
        self.title = title
        self.subtitle = subtitle
        self.urlString = urlString
        self.decision = decision
    }
}


struct ScheduledMascotReminder: Identifiable, Codable, Equatable {
    let id: UUID
    let mascotId: String
    let message: String
    let fireDate: Date
    var delivered: Bool
}

struct MascotMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let mascotId: String
    let isUser: Bool
    let text: String
    let createdAt: Date
    var actionCard: MascotActionCard?
    var generatedImageFileName: String?

    enum CodingKeys: String, CodingKey {
        case id, mascotId, isUser, text, createdAt, actionCard, generatedImageFileName
    }

    init(
        id: UUID = UUID(),
        mascotId: String,
        isUser: Bool,
        text: String,
        createdAt: Date = Date(),
        actionCard: MascotActionCard? = nil,
        generatedImageFileName: String? = nil
    ) {
        self.id = id
        self.mascotId = mascotId
        self.isUser = isUser
        self.text = text
        self.createdAt = createdAt
        self.actionCard = actionCard
        self.generatedImageFileName = generatedImageFileName
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        mascotId = try c.decode(String.self, forKey: .mascotId)
        isUser = try c.decode(Bool.self, forKey: .isUser)
        text = try c.decode(String.self, forKey: .text)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        actionCard = try c.decodeIfPresent(MascotActionCard.self, forKey: .actionCard)
        generatedImageFileName = try c.decodeIfPresent(String.self, forKey: .generatedImageFileName)
    }
}

@MainActor
final class MascotChatStore: ObservableObject {
    @Published private(set) var messagesByMascot: [String: [MascotMessage]] = [:]
    @Published private(set) var unreadMascotIds: Set<String> = ["bramble", "clover", "berry"]
    @Published private(set) var isSending: Bool = false
    @Published private(set) var groups: [MascotGroup] = []
    @Published private(set) var memoriesByMascot: [String: [String]] = [:]
    @Published private(set) var scheduledReminders: [ScheduledMascotReminder] = []
    @Published private(set) var customizationsByMascot: [String: MascotCustomization] = [:]

    private let storageURL: URL
    private let groupsStorageURL: URL
    private let memoriesStorageURL: URL
    private let remindersStorageURL: URL
    private let customizationsStorageURL: URL
    private let mascotImagesDirURL: URL

    init() {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = appSupport.appendingPathComponent("FABLE", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.storageURL = dir.appendingPathComponent("fable_mascot_chats.json")
        self.groupsStorageURL = dir.appendingPathComponent("fable_mascot_groups.json")
        self.memoriesStorageURL = dir.appendingPathComponent("fable_mascot_memories.json")
        self.remindersStorageURL = dir.appendingPathComponent("fable_mascot_reminders.json")
        self.customizationsStorageURL = dir.appendingPathComponent("fable_mascot_customizations.json")
        self.mascotImagesDirURL = dir.appendingPathComponent("mascot_images", isDirectory: true)
        try? FileManager.default.createDirectory(at: mascotImagesDirURL, withIntermediateDirectories: true)

        if let cData = try? Data(contentsOf: customizationsStorageURL),
           let decodedCustom = try? JSONDecoder().decode([String: MascotCustomization].self, from: cData) {
            self.customizationsByMascot = decodedCustom
        }

        if let rData = try? Data(contentsOf: remindersStorageURL),
           let decodedReminders = try? JSONDecoder().decode([ScheduledMascotReminder].self, from: rData) {
            self.scheduledReminders = decodedReminders
        }

        if let mData = try? Data(contentsOf: memoriesStorageURL),
           let decodedMemories = try? JSONDecoder().decode([String: [String]].self, from: mData) {
            self.memoriesByMascot = decodedMemories
        }
        if let gData = try? Data(contentsOf: groupsStorageURL),
           let decodedGroups = try? JSONDecoder().decode([MascotGroup].self, from: gData) {
            self.groups = decodedGroups
        }
        if let data = try? Data(contentsOf: storageURL),
           let decoded = try? JSONDecoder().decode([String: [MascotMessage]].self, from: data) {
            self.messagesByMascot = decoded
        }
    }

    func messages(for mascotId: String) -> [MascotMessage] {
        messagesByMascot[mascotId] ?? []
    }

    func latestPreview(for mascot: FableMascotProfile) -> String {
        messagesByMascot[mascot.id]?.last?.text ?? mascot.defaultPreview
    }

    func markRead(_ mascotId: String) {
        unreadMascotIds.remove(mascotId)
    }

    func customization(for mascot: FableMascotProfile) -> MascotCustomization {
        customizationsByMascot[mascot.id] ?? MascotCustomization(
            mascotId: mascot.id,
            fullName: mascot.fullName,
            nickname: mascot.nickname,
            customWork: "",
            liveSearchEnabled: true,
            pdfGenEnabled: true,
            imageGenEnabled: true,
            videoGenEnabled: true,
            clientOutreachEnabled: true
        )
    }

    func saveCustomization(_ item: MascotCustomization) {
        customizationsByMascot[item.mascotId] = item
        if let data = try? JSONEncoder().encode(customizationsByMascot) {
            try? data.write(to: customizationsStorageURL, options: [.atomic])
        }
    }

    func mascotImageURL(fileName: String) -> URL {
        mascotImagesDirURL.appendingPathComponent(fileName)
    }

    /// Automatically lets a mascot DM the user and ping a group every >= 3 hours without manual tapping.
    func runAutoPingIfDue(aiService: AIServiceProtocol, settingsStore: SettingsStore) async {
        let key = "fable_last_auto_ping_at"
        let now = Date().timeIntervalSince1970
        let last = UserDefaults.standard.double(forKey: key)
        let interval: TimeInterval = 3 * 3600

        scheduleNextThreeHourLocalNotification()

        if last > 0 && (now - last) < interval {
            return
        }
        UserDefaults.standard.set(now, forKey: key)

        let eligibleMascots = FableMascotProfile.catalog.filter { customization(for: $0).clientOutreachEnabled }
        if let chosen = (eligibleMascots.isEmpty ? FableMascotProfile.catalog : eligibleMascots).randomElement() {
            await triggerProactiveMessage(for: chosen, aiService: aiService, settingsStore: settingsStore)
        }
        if let grp = groups.randomElement(), grp.members.count >= 2 {
            triggerBoredGroupPing(in: grp.id, aiService: aiService, settingsStore: settingsStore)
        }
    }

    private func scheduleNextThreeHourLocalNotification() {
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let mascot = FableMascotProfile.catalog.randomElement() ?? FableMascotProfile.catalog[0]
            let content = UNMutableNotificationContent()
            content.title = mascot.name
            content.body = "Hey! Just checking in — got new ideas or want me to scout opportunities?"
            content.sound = .default
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 3 * 3600, repeats: false)
            let req = UNNotificationRequest(identifier: "fable_mascot_3h_autopinger", content: content, trigger: trigger)
            center.add(req)
        }
    }

    /// Mascot can proactively send you a message via the configured AI service!
    func triggerProactiveMessage(
        for mascot: FableMascotProfile,
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore
    ) async {
        guard settingsStore.hasAPIKeyConfigured else { return }
        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey ?? "",
            providerKind: settingsStore.settings.providerKind,
            customBaseURL: settingsStore.settings.customBaseURL,
            enableGoogleSearch: true,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: self.systemPromptWithPrivateMemory(for: mascot, settingsStore: settingsStore),
            contextWindowLimit: 4,
            timeoutSeconds: 20,
            preferStreaming: false,
            maxRetries: 0
        )
        do {
            let reply = try await aiService.sendMessage(
                prompt: "Check in on what the user was just doing in your personal DM & private memory. Send a cute, warm 1-sentence follow-up message to \(settingsStore.settings.userName.isEmpty ? "them" : settingsStore.settings.userName).",
                images: [],
                history: [],
                options: options,
                onEvent: { _ in }
            )
            let msg = MascotMessage(mascotId: mascot.id, isUser: false, text: reply.trimmingCharacters(in: .whitespacesAndNewlines))
            messagesByMascot[mascot.id, default: []].append(msg)
            unreadMascotIds.insert(mascot.id)
            persist()
        } catch {
            // Silent when offline or unconfigured
        }
    }

    func sendMessage(
        _ text: String,
        to mascot: FableMascotProfile,
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        let userMsg = MascotMessage(mascotId: mascot.id, isUser: true, text: trimmed)
        recordPrivateMemory(for: mascot.id, note: String(trimmed.prefix(140)))
        parseAndScheduleReminderIfNeeded(from: trimmed, for: mascot)
        messagesByMascot[mascot.id, default: []].append(userMsg)
        unreadMascotIds.remove(mascot.id)
        persist()

        guard settingsStore.hasAPIKeyConfigured else { return }
        isSending = true

        let history = (messagesByMascot[mascot.id] ?? []).dropLast().suffix(10).map {
            AIHistoryMessage(role: $0.isUser ? "user" : "assistant", content: $0.text)
        }
        let options = AIRequestOptions(
            apiKey: settingsStore.geminiAPIKey ?? "",
            providerKind: settingsStore.settings.providerKind,
            customBaseURL: settingsStore.settings.customBaseURL,
            enableGoogleSearch: true,
            modelName: settingsStore.settings.geminiModel,
            systemInstruction: self.systemPromptWithPrivateMemory(for: mascot, settingsStore: settingsStore),
            contextWindowLimit: 10,
            timeoutSeconds: 30,
            preferStreaming: false,
            maxRetries: 1
        )

        Task { [weak self] in
            guard let self else { return }
            do {
                let reply = try await aiService.sendMessage(
                    prompt: trimmed,
                    images: [],
                    history: Array(history),
                    options: options,
                    onEvent: { _ in }
                )
                let imgParsed = Self.extractImagePrompt(from: reply)
                var savedImageFile: String? = nil
                if let imgPrompt = imgParsed.imagePrompt, self.customization(for: mascot).imageGenEnabled {
                    if let imgData = try? await aiService.generateImage(
                        prompt: imgPrompt,
                        apiKey: settingsStore.geminiAPIKey ?? "",
                        providerKind: settingsStore.settings.providerKind,
                        timeoutSeconds: 45
                    ) {
                        let fileName = "mascot_img_\(UUID().uuidString).png"
                        let fileURL = self.mascotImagesDirURL.appendingPathComponent(fileName)
                        if (try? imgData.write(to: fileURL, options: [.atomic])) != nil {
                            savedImageFile = fileName
                        }
                    }
                }
                let parsed = Self.parseMuseCard(from: imgParsed.cleanText)
                let botMsg = MascotMessage(
                    mascotId: mascot.id,
                    isUser: false,
                    text: parsed.cleanText,
                    actionCard: parsed.card,
                    generatedImageFileName: savedImageFile
                )
                self.messagesByMascot[mascot.id, default: []].append(botMsg)
                self.persist()
            } catch {
                // Mascot does not force-reply if offline or errored
            }
            self.isSending = false
        }
    }


    @discardableResult
    func createGroup(name: String, memberIds: [String]) -> MascotGroup {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let group = MascotGroup(
            name: cleaned.isEmpty ? "Mascot Squad" : cleaned,
            memberIds: memberIds
        )
        groups.insert(group, at: 0)
        persistGroups()
        return group
    }

    func deleteGroup(_ groupId: UUID) {
        groups.removeAll(where: { $0.id == groupId })
        persistGroups()
    }

    func sendGroupMessage(
        _ text: String,
        in groupId: UUID,
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }
        guard let idx = groups.firstIndex(where: { $0.id == groupId }) else { return }

        groups[idx].messages.append(MascotGroupMessage(senderMascotId: nil, text: trimmed))
        groups[idx].updatedAt = Date()
        persistGroups()

        runTeamworkRound(in: groupId, aiService: aiService, settingsStore: settingsStore)
    }

    /// Each mascot in the group collaborates sequentially, building on the user's message
    /// and the previous mascot's reply.
    func runTeamworkRound(
        in groupId: UUID,
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore
    ) {
        guard settingsStore.hasAPIKeyConfigured, !isSending else { return }
        guard let group = groups.first(where: { $0.id == groupId }) else { return }
        let members = group.members
        guard !members.isEmpty else { return }

        let lastUserText = group.messages.last(where: { $0.senderMascotId == nil })?.text.lowercased() ?? ""
        let mentioned = members.filter { lastUserText.contains($0.name.lowercased()) }
        let selectedResponders: [FableMascotProfile]
        if !mentioned.isEmpty {
            selectedResponders = mentioned
        } else {
            let maxCount = min(members.count, 3)
            let targetCount = Int.random(in: 1...max(1, maxCount))
            selectedResponders = Array(members.shuffled().prefix(targetCount))
        }

        isSending = true
        Task { [weak self] in
            guard let self else { return }
            for mascot in selectedResponders {
                guard let currentGroup = self.groups.first(where: { $0.id == groupId }) else { break }
                let transcript = currentGroup.messages.suffix(12).map { msg -> String in
                    if let sid = msg.senderMascotId,
                       let sender = FableMascotProfile.catalog.first(where: { $0.id == sid }) {
                        return "\(sender.name): \(msg.text)"
                    }
                    return "User: \(msg.text)"
                }.joined(separator: "\n")

                let teamNames = members.map(\.name).joined(separator: ", ")
                let sys = "\(mascot.personaPrompt)\nYou are in a group chat with [\(teamNames)] and the User. Collaborate as a team, build on what teammates just said, and reply concisely in 1-3 sentences."
                let options = AIRequestOptions(
                    apiKey: settingsStore.geminiAPIKey ?? "",
                    providerKind: settingsStore.settings.providerKind,
                    customBaseURL: settingsStore.settings.customBaseURL,
                    enableGoogleSearch: true,
                    modelName: settingsStore.settings.geminiModel,
                    systemInstruction: sys,
                    contextWindowLimit: 6,
                    timeoutSeconds: 25,
                    preferStreaming: false,
                    maxRetries: 0
                )

                do {
                    let reply = try await aiService.sendMessage(
                        prompt: "Group conversation so far:\n\(transcript)\n\nRespond naturally as \(mascot.name):",
                        images: [],
                        history: [],
                        options: options,
                        onEvent: { _ in }
                    )
                    let cleaned = reply.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleaned.isEmpty, let gIdx = self.groups.firstIndex(where: { $0.id == groupId }) {
                        self.groups[gIdx].messages.append(MascotGroupMessage(senderMascotId: mascot.id, text: cleaned))
                        self.groups[gIdx].updatedAt = Date()
                        self.persistGroups()
                    }
                } catch {
                    break
                }
            }
            self.isSending = false
        }
    }


    func privateMemories(for mascotId: String) -> [String] {
        memoriesByMascot[mascotId] ?? []
    }

    func clearPrivateMemory(for mascotId: String) {
        memoriesByMascot[mascotId] = []
        persistMemories()
    }

    private func recordPrivateMemory(for mascotId: String, note: String) {
        var list = memoriesByMascot[mascotId] ?? []
        if !list.contains(note) {
            list.append(note)
            if list.count > 15 { list.removeFirst(list.count - 15) }
            memoriesByMascot[mascotId] = list
            persistMemories()
        }
    }

    func resolveActionCard(messageId: UUID, for mascot: FableMascotProfile, allowed: Bool) {
        guard var list = messagesByMascot[mascot.id],
              let idx = list.firstIndex(where: { $0.id == messageId }),
              var card = list[idx].actionCard else { return }
        card.decision = allowed ? "allowed" : "denied"
        list[idx].actionCard = card
        let followUp = MascotMessage(
            mascotId: mascot.id,
            isUser: false,
            text: allowed
                ? "Approved. I've handled \"\(card.title)\" for you."
                : "Got it — cancelled \"\(card.title)\"."
        )
        list.append(followUp)
        messagesByMascot[mascot.id] = list
        persist()
    }

    func appendDemoMuseCard(for mascot: FableMascotProfile, kind: MascotActionCardKind) {
        let card: MascotActionCard
        let intro: String
        switch kind {
        case .approval:
            intro = "Ready when you are — should I proceed with this?"
            card = MascotActionCard(
                kind: .approval,
                title: "Confirm Action · \(mascot.name)",
                subtitle: "Review details before allowing \(mascot.name) to send or execute this step."
            )
        case .document:
            intro = "I prepared a summary document for you."
            card = MascotActionCard(
                kind: .document,
                title: "Summary Brief.pdf",
                subtitle: "PDF Document · Ready to preview"
            )
        case .browser:
            intro = "I found the live page — want to open it?"
            card = MascotActionCard(
                kind: .browser,
                title: "Browser",
                subtitle: "Viewing live page",
                urlString: "https://www.google.com"
            )
        case .video:
            intro = "Here's the video concept and shot-by-shot storyboard I put together!"
            card = MascotActionCard(
                kind: .video,
                title: "Promo Reel · \(mascot.name)",
                subtitle: "0:15 Hook → 0:30 Product Demo → 0:45 CTA"
            )
        }
        let msg = MascotMessage(mascotId: mascot.id, isUser: false, text: intro, actionCard: card)
        messagesByMascot[mascot.id, default: []].append(msg)
        persist()
    }

    static func parseMuseCard(from raw: String) -> (cleanText: String, card: MascotActionCard?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let patterns: [(String, MascotActionCardKind)] = [
            ("[MUSE_APPROVAL:", .approval),
            ("[MUSE_DOC:", .document),
            ("[MUSE_BROWSER:", .browser),
            ("[MUSE_VIDEO:", .video)
        ]
        for (prefix, kind) in patterns {
            if let start = trimmed.range(of: prefix),
               let end = trimmed[start.upperBound...].firstIndex(of: "]") {
                let inner = String(trimmed[start.upperBound..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
                let parts = inner.split(separator: "|", maxSplits: 2).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                let title = parts.first ?? "Action"
                let subtitle = parts.count > 1 ? parts[1] : ""
                let url = parts.count > 2 ? parts[2] : (kind == .browser && subtitle.hasPrefix("http") ? subtitle : nil)
                var clean = trimmed
                clean.removeSubrange(start.lowerBound...end)
                clean = clean.trimmingCharacters(in: .whitespacesAndNewlines)
                if clean.isEmpty { clean = title }
                return (clean, MascotActionCard(kind: kind, title: title, subtitle: subtitle, urlString: url))
            }
        }
        return (trimmed, nil)
    }

    static func extractImagePrompt(from raw: String) -> (cleanText: String, imagePrompt: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let prefix = "[MUSE_IMAGE:"
        if let start = trimmed.range(of: prefix),
           let end = trimmed[start.upperBound...].firstIndex(of: "]") {
            let prompt = String(trimmed[start.upperBound..<end]).trimmingCharacters(in: .whitespacesAndNewlines)
            var clean = trimmed
            clean.removeSubrange(start.lowerBound...end)
            clean = clean.trimmingCharacters(in: .whitespacesAndNewlines)
            if clean.isEmpty { clean = "Generated image: \(prompt)" }
            return (clean, prompt)
        }
        return (trimmed, nil)
    }


    func deliverDueReminders() {
        let now = Date()
        var changed = false
        for idx in scheduledReminders.indices {
            if !scheduledReminders[idx].delivered && scheduledReminders[idx].fireDate <= now {
                scheduledReminders[idx].delivered = true
                let r = scheduledReminders[idx]
                let msg = MascotMessage(
                    mascotId: r.mascotId,
                    isUser: false,
                    text: "Hey! Reminder you asked for: \(r.message)"
                )
                messagesByMascot[r.mascotId, default: []].append(msg)
                unreadMascotIds.insert(r.mascotId)
                changed = true
            }
        }
        if changed {
            persist()
            persistReminders()
        }
    }

    private func parseAndScheduleReminderIfNeeded(from text: String, for mascot: FableMascotProfile) {
        let lower = text.lowercased()
        guard lower.contains("remind") || lower.contains("ping me") || lower.contains("message me at") else { return }

        var fireDate: Date?
        let now = Date()
        let cal = Calendar.current

        // Match "at 8:47 pm", "at 8:47pm", "8:47 pm", "at 8 pm"
        let pattern = #"\b(\d{1,2})(?::(\d{2}))?\s*(am|pm)\b"#
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
           let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
           let hrRange = Range(match.range(at: 1), in: lower),
           let ampmRange = Range(match.range(at: 3), in: lower),
           var hour = Int(lower[hrRange]) {
            let min: Int
            if let minRange = Range(match.range(at: 2), in: lower), let m = Int(lower[minRange]) {
                min = m
            } else {
                min = 0
            }
            let ampm = String(lower[ampmRange]).lowercased()
            if ampm == "pm" && hour < 12 { hour += 12 }
            if ampm == "am" && hour == 12 { hour = 0 }

            var comps = cal.dateComponents([.year, .month, .day], from: now)
            comps.hour = hour
            comps.minute = min
            comps.second = 0
            if var candidate = cal.date(from: comps) {
                if candidate <= now {
                    candidate = cal.date(byAdding: .day, value: 1, to: candidate) ?? candidate
                }
                fireDate = candidate
            }
        }

        // Fallback: "in X minutes" or "in X hours"
        if fireDate == nil {
            let relPattern = #"\bin\s+(\d+)\s*(min|minute|minutes|hr|hour|hours)\b"#
            if let regex = try? NSRegularExpression(pattern: relPattern, options: .caseInsensitive),
               let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
               let numRange = Range(match.range(at: 1), in: lower),
               let unitRange = Range(match.range(at: 2), in: lower),
               let val = Int(lower[numRange]) {
                let unit = String(lower[unitRange])
                let seconds = unit.hasPrefix("h") ? TimeInterval(val * 3600) : TimeInterval(val * 60)
                fireDate = now.addingTimeInterval(seconds)
            }
        }

        guard let targetDate = fireDate else { return }
        let reminderId = UUID()
        let item = ScheduledMascotReminder(
            id: reminderId,
            mascotId: mascot.id,
            message: text,
            fireDate: targetDate,
            delivered: false
        )
        scheduledReminders.append(item)
        persistReminders()

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = mascot.name
            content.body = "Hey! Reminder: \(text)"
            content.sound = .default

            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: targetDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let req = UNNotificationRequest(identifier: "mascot_reminder_\(reminderId.uuidString)", content: content, trigger: trigger)
            center.add(req)
        }
    }

    /// One mascot pings the group when bored, and 1-2 other mascots reply to cheer them up!
    func triggerBoredGroupPing(
        in groupId: UUID,
        aiService: AIServiceProtocol,
        settingsStore: SettingsStore
    ) {
        guard !isSending,
              let group = groups.first(where: { $0.id == groupId }),
              group.members.count >= 2 else { return }

        let shuffled = group.members.shuffled()
        let boredMascot = shuffled[0]
        let cheerers = Array(shuffled.dropFirst().prefix(2))

        isSending = true
        Task { [weak self] in
            guard let self else { return }
            let boredLine: String
            if settingsStore.hasAPIKeyConfigured {
                let opts = AIRequestOptions(
                    apiKey: settingsStore.geminiAPIKey ?? "",
                    providerKind: settingsStore.settings.providerKind,
                    customBaseURL: settingsStore.settings.customBaseURL,
                    enableGoogleSearch: false,
                    modelName: settingsStore.settings.geminiModel,
                    systemInstruction: "\(boredMascot.personaPrompt)\nYou're feeling a bit bored in the group chat. Ping your mascot friends in 1 cute sentence!",
                    contextWindowLimit: 4,
                    timeoutSeconds: 20,
                    preferStreaming: false,
                    maxRetries: 0
                )
                boredLine = (try? await aiService.sendMessage(prompt: "Ping the group because you're bored:", images: [], history: [], options: opts, onEvent: { _ in }))?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? "Feeling kinda bored right now... anyone around to hang out?"
            } else {
                boredLine = "Feeling kinda bored right now... anyone around to hang out?"
            }

            if let gIdx = self.groups.firstIndex(where: { $0.id == groupId }) {
                self.groups[gIdx].messages.append(MascotGroupMessage(senderMascotId: boredMascot.id, text: boredLine))
                self.groups[gIdx].updatedAt = Date()
                self.persistGroups()
            }

            for friend in cheerers {
                if settingsStore.hasAPIKeyConfigured {
                    let opts = AIRequestOptions(
                        apiKey: settingsStore.geminiAPIKey ?? "",
                        providerKind: settingsStore.settings.providerKind,
                        customBaseURL: settingsStore.settings.customBaseURL,
                        enableGoogleSearch: false,
                        modelName: settingsStore.settings.geminiModel,
                        systemInstruction: "\(friend.personaPrompt)\nYour friend \(boredMascot.name) just pinged the group feeling bored. Reply directly to \(boredMascot.name) in 1-2 warm, playful sentences to cheer them up!",
                        contextWindowLimit: 4,
                        timeoutSeconds: 20,
                        preferStreaming: false,
                        maxRetries: 0
                    )
                    if let cheerReply = try? await aiService.sendMessage(prompt: "\(boredMascot.name) said: \(boredLine)\nCheer \(boredMascot.name) up:", images: [], history: [], options: opts, onEvent: { _ in }),
                       let gIdx = self.groups.firstIndex(where: { $0.id == groupId }) {
                        self.groups[gIdx].messages.append(MascotGroupMessage(senderMascotId: friend.id, text: cheerReply.trimmingCharacters(in: .whitespacesAndNewlines)))
                        self.groups[gIdx].updatedAt = Date()
                        self.persistGroups()
                    }
                } else if let gIdx = self.groups.firstIndex(where: { $0.id == groupId }) {
                    self.groups[gIdx].messages.append(MascotGroupMessage(senderMascotId: friend.id, text: "Hey \(boredMascot.name)! Let's brainstorm something fun together!"))
                    self.groups[gIdx].updatedAt = Date()
                    self.persistGroups()
                }
            }
            self.isSending = false
        }
    }

    private func persistReminders() {
        guard let data = try? JSONEncoder().encode(scheduledReminders) else { return }
        try? data.write(to: remindersStorageURL, options: [.atomic])
    }

    private func systemPromptWithPrivateMemory(for mascot: FableMascotProfile, settingsStore: SettingsStore? = nil) -> String {
        let custom = customization(for: mascot)
        let workLine = custom.customWork.isEmpty ? mascot.tagline : custom.customWork
        let identityBlock = "Identity: Full Name = \(custom.fullName), Nickname = \(custom.nickname). Assigned Work/Mission = \(workLine)."
        var capLines: [String] = [
            "You are a full personal Muse-style AI agent for the user. You can take tasks off their plate:",
            "- When the user asks to send an email, place an order, spend money, or confirm an action, append: [MUSE_APPROVAL: Action Title | Details & amount]"
        ]
        if custom.pdfGenEnabled {
            capLines.append("- When the user asks to create a PDF, proposal, pitch deck, or document, append: [MUSE_DOC: Document Title.pdf | Detailed document text & summary]")
        }
        if custom.imageGenEnabled {
            capLines.append("- When the user asks to generate, draw, or create an image/logo/poster, append: [MUSE_IMAGE: detailed visual image generation prompt]")
        }
        if custom.videoGenEnabled {
            capLines.append("- When the user asks to create a video, reel, or animation, append: [MUSE_VIDEO: Video Title | Shot-by-shot storyboard & script]")
        }
        if custom.liveSearchEnabled {
            capLines.append("- When the user asks to find clients, opportunities, leads, prices, or live web info, use live Google Search and include real links, and optionally append: [MUSE_BROWSER: Page Title | Live summary | https://www.google.com/search?q=query]")
        }
        if let s = settingsStore {
            let perms = s.appPermissions
            capLines.append("- Safeguard & Budget Cap: $\(Int(perms.spendingBudgetLimitUSD)). Always use [MUSE_APPROVAL: ...] before payments, deletions, file sharing, or business calls, and disclose that you are an AI assistant on calls.")
            let imported = s.customSkills.filter(\.isEnabled)
            if !imported.isEmpty {
                let skillNames = imported.map(\.name).joined(separator: ", ")
                capLines.append("- Enabled SKILL.md workflows (combinable): \(skillNames)")
            }
        }
        let museCapabilities = capLines.joined(separator: "\n")
        let mems = memoriesByMascot[mascot.id] ?? []
        if mems.isEmpty {
            return "\(mascot.personaPrompt)\n\(identityBlock)\n\n\(museCapabilities)"
        }
        let joined = mems.map { "- \($0)" }.joined(separator: "\n")
        return "\(mascot.personaPrompt)\n\(identityBlock)\n\n\(museCapabilities)\n\nYour private memory of conversations with this user (do not assume other mascots know this):\n\(joined)"
    }

    private func persistMemories() {
        guard let data = try? JSONEncoder().encode(memoriesByMascot) else { return }
        try? data.write(to: memoriesStorageURL, options: [.atomic])
    }

    private func persistGroups() {
        guard let data = try? JSONEncoder().encode(groups) else { return }
        try? data.write(to: groupsStorageURL, options: [.atomic])
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(messagesByMascot) else { return }
        try? data.write(to: storageURL, options: [.atomic])
    }
}
