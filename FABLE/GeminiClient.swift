import Foundation
import Combine
import Network

/// FABLE talks only to its own hosted inference service.
/// The endpoint is supplied by the app build configuration; no third-party
/// model-provider key is embedded in the iOS application.
struct FableAIClient {
    enum ClientError: LocalizedError {
        case notConfigured
        case offline
        case badResponse
        case server(String)

        var errorDescription: String? {
            switch self {
            case .notConfigured:
                return "FABLE AI service is not connected yet. The app and saved chats remain available offline."
            case .offline:
                return "You're offline. Your message is saved and can be sent when you're connected."
            case .badResponse:
                return "FABLE AI returned an unexpected response."
            case .server(let message):
                return message
            }
        }
    }

    private var endpoint: URL? {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "FABLE_AI_ENDPOINT") as? String,
              !raw.isEmpty, let url = URL(string: raw), url.scheme == "https" else { return nil }
        return url
    }

    func reply(to prompt: String, conversation: [FablePromptMessage]) async throws -> String {
        guard let endpoint else { throw ClientError.notConfigured }
        guard NetworkStatus.shared.isOnline else { throw ClientError.offline }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.timeoutInterval = 120
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = try JSONEncoder().encode(FableInferenceRequest(
            message: prompt,
            history: conversation
        ))

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClientError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let payload = try? JSONDecoder().decode(FableErrorResponse.self, from: data)
            throw ClientError.server(payload?.error ?? "FABLE AI service error (HTTP \(http.statusCode)).")
        }
        guard let result = try? JSONDecoder().decode(FableInferenceResponse.self, from: data),
              !result.reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ClientError.badResponse
        }
        return result.reply
    }
}

struct FablePromptMessage: Codable {
    let role: String
    let content: String
}

private struct FableInferenceRequest: Codable {
    let message: String
    let history: [FablePromptMessage]
}

private struct FableInferenceResponse: Codable {
    let reply: String
}

private struct FableErrorResponse: Codable {
    let error: String?
}



final class NetworkStatus: ObservableObject {
    static let shared = NetworkStatus()
    @Published private(set) var isOnline = false
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "fable.network.monitor")
    private init() {
        monitor.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async { self?.isOnline = path.status == .satisfied }
        }
        monitor.start(queue: queue)
    }
}
