import Foundation

enum ResponseFontStyle: String, Codable, CaseIterable, Equatable {
    case serif = "Serif (Editorial)"
    case sfPro = "SF Pro"
}

struct AppSettings: Codable, Equatable {
    var userName: String
    var hasCompletedOnboarding: Bool
    var geminiModel: String
    var customInstructions: String
    var responseFontStyle: ResponseFontStyle
    var contextWindowLimit: Int
    var streamingEnabled: Bool
    var requestTimeoutSeconds: Int
    var thinkHarderDefault: Bool
    var installedPluginIds: Set<String>
    var enabledSkillIds: Set<String>

    static let availableModels: [String] = [
        "gemini-2.5-flash",
        "gemini-2.5-pro",
        "gemini-2.0-flash"
    ]

    static let defaultSettings = AppSettings(
        userName: "",
        hasCompletedOnboarding: false,
        geminiModel: "gemini-2.5-flash",
        customInstructions: "",
        responseFontStyle: .serif,
        contextWindowLimit: 20,
        streamingEnabled: true,
        requestTimeoutSeconds: 60,
        thinkHarderDefault: false,
        installedPluginIds: [],
        enabledSkillIds: ["structured-brief", "visual-charts"]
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
