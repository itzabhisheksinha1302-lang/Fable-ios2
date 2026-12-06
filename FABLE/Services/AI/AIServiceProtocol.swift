import Foundation

struct AIHistoryMessage: Codable, Equatable {
    let role: String
    let content: String
}

struct AIImagePart: Equatable {
    let mimeType: String
    let data: Data
}

enum AIServiceError: LocalizedError, Equatable {
    case apiKeyNotConfigured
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
        case .apiKeyNotConfigured:
            return "Add your Gemini API key in Settings to start generating responses."
        case .offline:
            return "You're offline. Your message is saved locally and can be retried once you reconnect."
        case .duplicateRequest:
            return "A request is already in progress for this conversation."
        case .cancelled:
            return "Generation was cancelled."
        case .timeout:
            return "The AI request timed out before completing. Tap Retry to try again."
        case .serverError(let code, let message):
            return message.isEmpty ? "API error (HTTP \(code))." : message
        case .malformedResponse:
            return "The AI service returned an unexpected or malformed JSON response."
        case .emptyResponse:
            return "The AI service returned an empty reply."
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

struct AISourceLink: Codable, Equatable, Hashable {
    let title: String
    let urlString: String
}

enum AILifecycleEvent: Equatable {
    case requestStarted
    case waitingForServer
    case receivingChunk(String)
    case receivedSources([AISourceLink])
    case completed(String)
}

struct AIRequestOptions: Equatable {
    let apiKey: String?
    let providerKind: AIProviderKind
    let customBaseURL: String
    let enableGoogleSearch: Bool
    let modelName: String
    let systemInstruction: String?
    let contextWindowLimit: Int
    let timeoutSeconds: TimeInterval
    let preferStreaming: Bool
    let maxRetries: Int

    init(
        apiKey: String?,
        providerKind: AIProviderKind = .gemini,
        customBaseURL: String = "",
        enableGoogleSearch: Bool = true,
        modelName: String = "gemini-3.8-flash",
        systemInstruction: String? = nil,
        contextWindowLimit: Int = 20,
        timeoutSeconds: TimeInterval = 60,
        preferStreaming: Bool = true,
        maxRetries: Int = 1
    ) {
        self.apiKey = apiKey
        self.providerKind = providerKind
        self.customBaseURL = customBaseURL
        self.enableGoogleSearch = enableGoogleSearch
        self.modelName = modelName
        self.systemInstruction = systemInstruction
        self.contextWindowLimit = contextWindowLimit
        self.timeoutSeconds = timeoutSeconds
        self.preferStreaming = preferStreaming
        self.maxRetries = maxRetries
    }
}

protocol AIServiceProtocol {
    func fetchLiveModels(apiKey: String, providerKind: AIProviderKind, customBaseURL: String) async throws -> [String]
    func generateImage(prompt: String, apiKey: String, providerKind: AIProviderKind, timeoutSeconds: TimeInterval) async throws -> Data

    func sendMessage(
        prompt: String,
        images: [AIImagePart],
        history: [AIHistoryMessage],
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String
}
