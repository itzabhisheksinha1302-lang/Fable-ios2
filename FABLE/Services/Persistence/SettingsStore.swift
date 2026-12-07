import Foundation
import Combine

final class SettingsStore: ObservableObject {
    @Published private(set) var settings: AppSettings
    @Published private(set) var customConnectors: [FableConnector]
    @Published var customSkills: [CustomFableSkill] = []
    @Published var appPermissions: FableAppPermissions = .default

    private let defaults: UserDefaults
    private let storageKey: String
    private let connectorsKey: String
    private let customSkillsKey = "fable.custom_skills.v1"
    private let appPermissionsKey = "fable.app_permissions.v1"
    private let keychain: KeychainStoring

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = "fable.settings.v3",
        connectorsKey: String = "fable.connectors.v1",
        keychain: KeychainStoring = KeychainStore.shared
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.connectorsKey = connectorsKey
        self.keychain = keychain

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = Self.sanitized(decoded)
        } else {
            self.settings = .defaultSettings
        }

        if let connData = defaults.data(forKey: connectorsKey),
           let decodedConns = try? JSONDecoder().decode([FableConnector].self, from: connData) {
            self.customConnectors = decodedConns
        } else {
            self.customConnectors = []
        }

        if let sData = defaults.data(forKey: customSkillsKey),
           let decodedSkills = try? JSONDecoder().decode([CustomFableSkill].self, from: sData) {
            self.customSkills = decodedSkills
        }
        if let pData = defaults.data(forKey: appPermissionsKey),
           let decodedPerms = try? JSONDecoder().decode(FableAppPermissions.self, from: pData) {
            self.appPermissions = decodedPerms
        }
    }

    var humanVoiceAPIKey: String? {
        keychain.read(forAccount: KeychainStore.humanVoiceKeyAccount)
    }

    var resolvedHumanVoiceKey: String? {
        if let v = humanVoiceAPIKey?.trimmingCharacters(in: .whitespacesAndNewlines), !v.isEmpty {
            return v
        }
        if settings.providerKind == .gemini {
            return geminiAPIKey
        }
        return nil
    }

    func saveHumanVoiceAPIKey(_ rawKey: String) {
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            keychain.delete(forAccount: KeychainStore.humanVoiceKeyAccount)
        } else {
            keychain.save(trimmed, forAccount: KeychainStore.humanVoiceKeyAccount)
        }
        objectWillChange.send()
    }

    var geminiAPIKey: String? {
        keychain.read(forAccount: KeychainStore.geminiAPIKeyAccount)
    }

    var hasAPIKeyConfigured: Bool {
        guard let key = geminiAPIKey else { return false }
        return !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func updateAPIKey(_ key: String) {
        keychain.save(key, forAccount: KeychainStore.geminiAPIKeyAccount)
        objectWillChange.send()
    }

    func updateUserName(_ name: String) {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.userName = String(cleaned.prefix(60))
        persist()
    }

    func completeOnboarding(withName name: String) {
        updateUserName(name)
        settings.hasCompletedOnboarding = true
        persist()
    }

    func updateProviderKind(_ kind: AIProviderKind) {
        settings.providerKind = kind
        persist()
    }

    func updateCustomBaseURL(_ rawURL: String) {
        settings.customBaseURL = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func updateGeminiModel(_ model: String) {
        let cleaned = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return }
        settings.geminiModel = cleaned
        persist()
    }

    func updatePersonalityTone(_ tone: String) {
        settings.personalityTone = tone
        persist()
    }

    func updateWarmthLevel(_ val: Double) {
        settings.warmthLevel = val
        persist()
    }

    func updateEnthusiasmLevel(_ val: Double) {
        settings.enthusiasmLevel = val
        persist()
    }

    func updateEmojiLevel(_ val: Double) {
        settings.emojiLevel = val
        persist()
    }

    func updateCustomInstructions(_ text: String) {
        settings.customInstructions = String(text.prefix(2000))
        persist()
    }

    func updateResponseFontStyle(_ style: ResponseFontStyle) {
        settings.responseFontStyle = style
        persist()
    }

    func updateContextWindowLimit(_ limit: Int) {
        settings.contextWindowLimit = min(max(limit, 4), 100)
        persist()
    }

    func updateRequestTimeout(_ seconds: Int) {
        settings.requestTimeoutSeconds = min(max(seconds, 15), 180)
        persist()
    }

    func updateStreamingEnabled(_ enabled: Bool) {
        settings.streamingEnabled = enabled
        persist()
    }

    func updateThinkHarderDefault(_ enabled: Bool) {
        settings.thinkHarderDefault = enabled
        persist()
    }

    func updateOutreachWebhookURL(_ rawURL: String) {
        settings.outreachWebhookURL = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        persist()
    }

    func togglePluginInstalled(_ pluginId: String) {
        if settings.installedPluginIds.contains(pluginId) {
            settings.installedPluginIds.remove(pluginId)
        } else {
            settings.installedPluginIds.insert(pluginId)
        }
        persist()
    }

    func markPluginInstalled(_ pluginId: String) {
        settings.installedPluginIds.insert(pluginId)
        persist()
    }

    func toggleSkillEnabled(_ skillId: String) {
        if settings.enabledSkillIds.contains(skillId) {
            settings.enabledSkillIds.remove(skillId)
        } else {
            settings.enabledSkillIds.insert(skillId)
        }
        persist()
    }

    func addConnector(
        name: String,
        mcpURL: String,
        bearerToken: String? = nil,
        discoveredTools: [String] = [],
        isConnected: Bool = true
    ) {
        let cleanedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanedURL = mcpURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedName.isEmpty, !cleanedURL.isEmpty else { return }
        let token = bearerToken?.trimmingCharacters(in: .whitespacesAndNewlines)
        customConnectors.append(
            FableConnector(
                name: cleanedName,
                mcpURL: cleanedURL,
                bearerToken: (token?.isEmpty == true) ? nil : token,
                discoveredTools: discoveredTools,
                isConnected: isConnected
            )
        )
        persistConnectors()
    }

    func removeConnector(_ id: UUID) {
        customConnectors.removeAll(where: { $0.id == id })
        persistConnectors()
    }

    func saveAppPermissions(_ perms: FableAppPermissions) {
        appPermissions = perms
        if let data = try? JSONEncoder().encode(perms) {
            defaults.set(data, forKey: appPermissionsKey)
        }
    }

    func importSkill(fromMarkdown raw: String, fallbackName: String = "Imported Skill") {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        var name = fallbackName
        var desc = "Imported SKILL.md workflow"
        var body = trimmed

        if trimmed.hasPrefix("---") {
            let parts = trimmed.components(separatedBy: "---")
            if parts.count >= 3 {
                let frontmatter = parts[1]
                body = parts.dropFirst(2).joined(separator: "---").trimmingCharacters(in: .whitespacesAndNewlines)
                for line in frontmatter.components(separatedBy: .newlines) {
                    let clean = line.trimmingCharacters(in: .whitespaces)
                    if clean.lowercased().hasPrefix("name:") {
                        let val = clean.dropFirst(5).trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                        if !val.isEmpty { name = val }
                    } else if clean.lowercased().hasPrefix("description:") {
                        let val = clean.dropFirst(12).trimmingCharacters(in: CharacterSet(charactersIn: " \"'"))
                        if !val.isEmpty { desc = val }
                    }
                }
            }
        }

        let skill = CustomFableSkill(name: name, description: desc, instructions: body, isEnabled: true)
        customSkills.insert(skill, at: 0)
        persistCustomSkills()
    }

    func toggleCustomSkill(_ id: UUID) {
        guard let idx = customSkills.firstIndex(where: { $0.id == id }) else { return }
        customSkills[idx].isEnabled.toggle()
        persistCustomSkills()
    }

    func removeCustomSkill(_ id: UUID) {
        customSkills.removeAll(where: { $0.id == id })
        persistCustomSkills()
    }

    private func persistCustomSkills() {
        if let data = try? JSONEncoder().encode(customSkills) {
            defaults.set(data, forKey: customSkillsKey)
        }
    }

    func resetAllSettings() {
        settings = .defaultSettings
        customConnectors = []
        keychain.delete(forAccount: KeychainStore.geminiAPIKeyAccount)
        defaults.removeObject(forKey: storageKey)
        defaults.removeObject(forKey: connectorsKey)
    }

    private static func sanitized(_ value: AppSettings) -> AppSettings {
        var copy = value
        copy.contextWindowLimit = min(max(copy.contextWindowLimit, 4), 100)
        copy.requestTimeoutSeconds = min(max(copy.requestTimeoutSeconds, 15), 180)
        copy.userName = String(copy.userName.prefix(60))
        // Auto-migrate deprecated gemini-2.5-flash to gemini-3.5-flash-lite
        if copy.geminiModel == "gemini-2.5-flash" || copy.geminiModel.isEmpty {
            copy.geminiModel = "gemini-3.8-flash"
        }
        return copy
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: storageKey)
    }

    private func persistConnectors() {
        guard let data = try? JSONEncoder().encode(customConnectors) else { return }
        defaults.set(data, forKey: connectorsKey)
    }
}
