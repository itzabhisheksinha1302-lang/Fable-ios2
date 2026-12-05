import Foundation

struct AppSettings: Codable, Equatable {
    var userName: String
    var hasCompletedOnboarding: Bool
    /// Configurable HTTPS AI backend endpoint (separate from user-facing preferences,
    /// editable in Settings or injected via build config FABLE_AI_ENDPOINT).
    var customEndpointURL: String
    /// Maximum number of recent messages included as context history per request.
    var contextWindowLimit: Int
    /// Whether to request Server-Sent Events streaming when supported by the backend.
    var streamingEnabled: Bool
    /// Request timeout in seconds (bounded between 15 and 180).
    var requestTimeoutSeconds: Int
    /// Whether Think Harder mode is enabled by default for new messages.
    var thinkHarderDefault: Bool

    static let defaultSettings = AppSettings(
        userName: "",
        hasCompletedOnboarding: false,
        customEndpointURL: "",
        contextWindowLimit: 20,
        streamingEnabled: true,
        requestTimeoutSeconds: 60,
        thinkHarderDefault: false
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
