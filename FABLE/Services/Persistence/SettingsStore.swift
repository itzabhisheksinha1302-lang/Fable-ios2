import Foundation
import Combine

enum EndpointValidationError: LocalizedError, Equatable {
    case invalidURL
    case insecureScheme

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Enter a valid URL (for example, https://api.yourdomain.com/v1/chat)."
        case .insecureScheme:
            return "Production endpoints must use HTTPS. Local HTTP is allowed only for localhost/127.0.0.1 in DEBUG builds."
        }
    }
}

final class SettingsStore: ObservableObject {
    @Published private(set) var settings: AppSettings

    private let defaults: UserDefaults
    private let storageKey: String
    private let keychain: KeychainStoring
    private let infoDictionaryProvider: () -> [String: Any]?

    init(
        defaults: UserDefaults = .standard,
        storageKey: String = "fable.settings.v2",
        keychain: KeychainStoring = KeychainStore.shared,
        infoDictionaryProvider: @escaping () -> [String: Any]? = { Bundle.main.infoDictionary }
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
        self.keychain = keychain
        self.infoDictionaryProvider = infoDictionaryProvider

        if let data = defaults.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            self.settings = Self.sanitized(decoded)
        } else {
            self.settings = .defaultSettings
        }
    }

    /// Resolves the active AI endpoint URL:
    /// 1. User-configured endpoint in Settings (validated HTTPS)
    /// 2. Build-time `FABLE_AI_ENDPOINT` in Info.plist (validated HTTPS)
    var resolvedEndpointURL: URL? {
        let custom = settings.customEndpointURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty, let url = try? Self.validateEndpoint(custom) {
            return url
        }
        if let raw = infoDictionaryProvider()?["FABLE_AI_ENDPOINT"] as? String {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty, let url = try? Self.validateEndpoint(trimmed) {
                return url
            }
        }
        return nil
    }

    var isEndpointConfigured: Bool {
        resolvedEndpointURL != nil
    }

    var backendAuthToken: String? {
        keychain.read(forAccount: KeychainStore.backendAuthTokenAccount)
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

    func updateEndpoint(_ rawURL: String) throws {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            settings.customEndpointURL = ""
            persist()
            return
        }
        let validated = try Self.validateEndpoint(trimmed)
        settings.customEndpointURL = validated.absoluteString
        persist()
    }

    func updateBackendAuthToken(_ token: String) {
        keychain.save(token, forAccount: KeychainStore.backendAuthTokenAccount)
        objectWillChange.send()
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

    func resetAllSettings() {
        settings = .defaultSettings
        keychain.delete(forAccount: KeychainStore.backendAuthTokenAccount)
        defaults.removeObject(forKey: storageKey)
    }

    static func validateEndpoint(_ raw: String) throws -> URL {
        guard let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              let host = url.host, !host.isEmpty else {
            throw EndpointValidationError.invalidURL
        }
        if scheme == "https" {
            return url
        }
        #if DEBUG
        if scheme == "http" && (host == "localhost" || host == "127.0.0.1") {
            return url
        }
        #endif
        throw EndpointValidationError.insecureScheme
    }

    private static func sanitized(_ value: AppSettings) -> AppSettings {
        var copy = value
        copy.contextWindowLimit = min(max(copy.contextWindowLimit, 4), 100)
        copy.requestTimeoutSeconds = min(max(copy.requestTimeoutSeconds, 15), 180)
        copy.userName = String(copy.userName.prefix(60))
        return copy
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(settings) else { return }
        defaults.set(data, forKey: storageKey)
    }
}
