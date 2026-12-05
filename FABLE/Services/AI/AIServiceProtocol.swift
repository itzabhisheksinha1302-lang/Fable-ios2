import Foundation

struct AIHistoryMessage: Codable, Equatable {
    let role: String
    let content: String
}

struct AIRequestPayload: Codable, Equatable {
    let message: String
    let history: [AIHistoryMessage]
}

struct AIResponsePayload: Codable, Equatable {
    let reply: String
}

struct AIErrorPayload: Codable, Equatable {
    let error: String?
}

enum AIServiceError: LocalizedError, Equatable {
    case endpointNotConfigured
    case insecureEndpoint
    case offline
    case duplicateRequest
    case cancelled
    case timeout
    case serverError(statusCode: Int, message: String)
    case malformedResponse
    case emptyResponse
    case networkFailure(String)

    var errorDescription: String? {
        switch self {
        case .endpointNotConfigured:
            return "No FABLE AI backend endpoint is configured. Add your HTTPS server URL in Settings or build configuration."
        case .insecureEndpoint:
            return "The configured AI endpoint must use HTTPS."
        case .offline:
            return "You're offline. Your message is saved locally and can be retried once you reconnect."
        case .duplicateRequest:
            return "A request is already in progress for this conversation."
        case .cancelled:
            return "Generation was cancelled."
        case .timeout:
            return "The AI server timed out before replying. Tap Retry to try again."
        case .serverError(let code, let message):
            return message.isEmpty ? "Server error (HTTP \(code))." : message
        case .malformedResponse:
            return "The AI server returned an invalid or malformed JSON response."
        case .emptyResponse:
            return "The AI server returned an empty reply."
        case .networkFailure(let detail):
            return "Network error: \(detail)"
        }
    }

    var isTransient: Bool {
        switch self {
        case .timeout, .networkFailure:
            return true
        case .serverError(let code, _):
            return code == 429 || (500...599).contains(code)
        default:
            return false
        }
    }
}

enum AILifecycleEvent: Equatable {
    case requestStarted
    case waitingForServer
    case receivingChunk(String)
    case completed(String)
}

struct AIRequestOptions: Equatable {
    let endpointURL: URL?
    let authToken: String?
    let contextWindowLimit: Int
    let timeoutSeconds: TimeInterval
    let preferStreaming: Bool
    let maxRetries: Int

    init(
        endpointURL: URL?,
        authToken: String? = nil,
        contextWindowLimit: Int = 20,
        timeoutSeconds: TimeInterval = 60,
        preferStreaming: Bool = true,
        maxRetries: Int = 2
    ) {
        self.endpointURL = endpointURL
        self.authToken = authToken
        self.contextWindowLimit = contextWindowLimit
        self.timeoutSeconds = timeoutSeconds
        self.preferStreaming = preferStreaming
        self.maxRetries = maxRetries
    }
}

/// Provider-independent AI service contract.
/// Allows swapping the underlying backend or inference provider without touching UI code.
protocol AIServiceProtocol {
    func sendMessage(
        prompt: String,
        history: [AIHistoryMessage],
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String

    func checkBackendHealth(endpointURL: URL, authToken: String?, timeoutSeconds: TimeInterval) async -> Bool
}
