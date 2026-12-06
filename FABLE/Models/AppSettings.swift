import Foundation


enum AIProviderKind: String, Codable, CaseIterable, Equatable {
    case gemini = "Gemini"
    case openAICompatible = "OpenAI-Compatible (Groq / OpenRouter / Ollama)"
}

enum ResponseFontStyle: String, Codable, CaseIterable, Equatable {
    case serif = "Serif (Editorial)"
    case sfPro = "SF Pro"
}

struct AppSettings: Codable, Equatable {
    var userName: String
    var hasCompletedOnboarding: Bool
    var providerKind: AIProviderKind
    var customBaseURL: String
    var geminiModel: String
    var customInstructions: String
    var responseFontStyle: ResponseFontStyle
    var contextWindowLimit: Int
    var streamingEnabled: Bool
    var requestTimeoutSeconds: Int
    var thinkHarderDefault: Bool
    var installedPluginIds: Set<String>
    var enabledSkillIds: Set<String>
    var outreachWebhookURL: String
    var personalityTone: String = "Warm & Expressive"
    var warmthLevel: Double = 0.75
    var enthusiasmLevel: Double = 0.75
    var emojiLevel: Double = 0.65


    init(
        userName: String,
        hasCompletedOnboarding: Bool,
        providerKind: AIProviderKind,
        customBaseURL: String,
        geminiModel: String,
        customInstructions: String,
        responseFontStyle: ResponseFontStyle,
        contextWindowLimit: Int,
        streamingEnabled: Bool,
        requestTimeoutSeconds: Int,
        thinkHarderDefault: Bool,
        installedPluginIds: Set<String>,
        enabledSkillIds: Set<String>,
        outreachWebhookURL: String,
        personalityTone: String = "Warm & Expressive",
        warmthLevel: Double = 0.75,
        enthusiasmLevel: Double = 0.75,
        emojiLevel: Double = 0.65
    ) {
        self.userName = userName
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.providerKind = providerKind
        self.customBaseURL = customBaseURL
        self.geminiModel = geminiModel
        self.customInstructions = customInstructions
        self.responseFontStyle = responseFontStyle
        self.contextWindowLimit = contextWindowLimit
        self.streamingEnabled = streamingEnabled
        self.requestTimeoutSeconds = requestTimeoutSeconds
        self.thinkHarderDefault = thinkHarderDefault
        self.installedPluginIds = installedPluginIds
        self.enabledSkillIds = enabledSkillIds
        self.outreachWebhookURL = outreachWebhookURL
        self.personalityTone = personalityTone
        self.warmthLevel = warmthLevel
        self.enthusiasmLevel = enthusiasmLevel
        self.emojiLevel = emojiLevel
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings.defaultSettings
        userName = try c.decodeIfPresent(String.self, forKey: .userName) ?? d.userName
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? d.hasCompletedOnboarding
        providerKind = try c.decodeIfPresent(AIProviderKind.self, forKey: .providerKind) ?? d.providerKind
        customBaseURL = try c.decodeIfPresent(String.self, forKey: .customBaseURL) ?? d.customBaseURL
        geminiModel = try c.decodeIfPresent(String.self, forKey: .geminiModel) ?? d.geminiModel
        customInstructions = try c.decodeIfPresent(String.self, forKey: .customInstructions) ?? d.customInstructions
        responseFontStyle = try c.decodeIfPresent(ResponseFontStyle.self, forKey: .responseFontStyle) ?? d.responseFontStyle
        contextWindowLimit = try c.decodeIfPresent(Int.self, forKey: .contextWindowLimit) ?? d.contextWindowLimit
        streamingEnabled = try c.decodeIfPresent(Bool.self, forKey: .streamingEnabled) ?? d.streamingEnabled
        requestTimeoutSeconds = try c.decodeIfPresent(Int.self, forKey: .requestTimeoutSeconds) ?? d.requestTimeoutSeconds
        thinkHarderDefault = try c.decodeIfPresent(Bool.self, forKey: .thinkHarderDefault) ?? d.thinkHarderDefault
        installedPluginIds = try c.decodeIfPresent(Set<String>.self, forKey: .installedPluginIds) ?? d.installedPluginIds
        enabledSkillIds = try c.decodeIfPresent(Set<String>.self, forKey: .enabledSkillIds) ?? d.enabledSkillIds
        outreachWebhookURL = try c.decodeIfPresent(String.self, forKey: .outreachWebhookURL) ?? d.outreachWebhookURL
        personalityTone = try c.decodeIfPresent(String.self, forKey: .personalityTone) ?? d.personalityTone
        warmthLevel = try c.decodeIfPresent(Double.self, forKey: .warmthLevel) ?? d.warmthLevel
        enthusiasmLevel = try c.decodeIfPresent(Double.self, forKey: .enthusiasmLevel) ?? d.enthusiasmLevel
        emojiLevel = try c.decodeIfPresent(Double.self, forKey: .emojiLevel) ?? d.emojiLevel
    }

    static let availableModels: [String] = [
        "gemini-3.8-flash",
        "gemini-3.5-flash-lite",
        "gemini-3.5-flash",
        "gemini-2.5-pro"
    ]

    static let defaultSettings = AppSettings(
        userName: "",
        hasCompletedOnboarding: false,
        providerKind: .gemini,
        customBaseURL: "https://api.groq.com/openai/v1/chat/completions",
        geminiModel: "gemini-3.8-flash",
        customInstructions: "",
        responseFontStyle: .serif,
        contextWindowLimit: 20,
        streamingEnabled: true,
        requestTimeoutSeconds: 60,
        thinkHarderDefault: false,
        installedPluginIds: [],
        enabledSkillIds: ["structured-brief", "visual-charts"],
        outreachWebhookURL: ""
    )

    var displayInitials: String {
        let parts = userName
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(separator: " ")
        if parts.count >= 2 {
            return String(parts[0].prefix(1) + parts[1].prefix(1)).uppercased()
        }
        if let first = parts.first, !first.isEmpty {
            return String(first.prefix(2)).uppercased()
        }
        return "FA"
    }
}
