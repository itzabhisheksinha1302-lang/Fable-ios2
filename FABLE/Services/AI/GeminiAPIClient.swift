import Foundation

/// Direct Gemini REST + SSE streaming client using the user's Keychain-stored API key.
final class GeminiAPIClient: AIServiceProtocol {
    private let session: URLSession
    private let networkMonitor: NetworkMonitoring
    private let maxHistoryCharacters: Int

    init(
        session: URLSession = .shared,
        networkMonitor: NetworkMonitoring,
        maxHistoryCharacters: Int = 36_000
    ) {
        self.session = session
        self.networkMonitor = networkMonitor
        self.maxHistoryCharacters = maxHistoryCharacters
    }

    func sendMessage(
        prompt: String,
        images: [AIImagePart],
        history: [AIHistoryMessage],
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String {
        guard let apiKey = options.apiKey?.trimmingCharacters(in: .whitespacesAndNewlines),
              !apiKey.isEmpty else {
            throw AIServiceError.apiKeyNotConfigured
        }
        guard networkMonitor.isOnline else {
            throw AIServiceError.offline
        }

        let trimmedHistory = trimHistory(history, maxMessages: options.contextWindowLimit, maxCharacters: maxHistoryCharacters)
        let bodyData = try buildRequestBody(
            prompt: prompt,
            images: images,
            history: trimmedHistory,
            systemInstruction: options.systemInstruction
        )

        var lastError: Error = AIServiceError.networkFailure("Unknown failure")
        let attempts = max(1, options.maxRetries + 1)

        for attempt in 0..<attempts {
            try Task.checkCancellation()
            onEvent(.requestStarted)

            do {
                let reply = try await performSingleRequest(
                    apiKey: apiKey,
                    modelName: options.modelName,
                    body: bodyData,
                    options: options,
                    onEvent: onEvent
                )
                onEvent(.completed(reply))
                return reply
            } catch is CancellationError {
                throw AIServiceError.cancelled
            } catch let error as AIServiceError {
                lastError = error
                if error == .cancelled || !error.isTransient || attempt == attempts - 1 {
                    throw error
                }
            } catch let urlError as URLError {
                let mapped = mapURLError(urlError)
                lastError = mapped
                if mapped == .cancelled || !mapped.isTransient || attempt == attempts - 1 {
                    throw mapped
                }
            } catch {
                lastError = AIServiceError.networkFailure(error.localizedDescription)
                if attempt == attempts - 1 {
                    throw lastError
                }
            }

            let backoffNs = UInt64(600_000_000 * (1 << attempt))
            try await Task.sleep(nanoseconds: backoffNs)
        }

        throw lastError
    }

    // MARK: - Request Construction

    func buildRequestBody(
        prompt: String,
        images: [AIImagePart],
        history: [AIHistoryMessage],
        systemInstruction: String?
    ) throws -> Data {
        var contents: [[String: Any]] = []

        for msg in history {
            let mappedRole = (msg.role == "assistant" || msg.role == "model") ? "model" : "user"
            contents.append([
                "role": mappedRole,
                "parts": [["text": msg.content]]
            ])
        }

        var currentParts: [[String: Any]] = [["text": prompt]]
        for img in images {
            currentParts.append([
                "inline_data": [
                    "mime_type": img.mimeType,
                    "data": img.data.base64EncodedString()
                ]
            ])
        }
        contents.append([
            "role": "user",
            "parts": currentParts
        ])

        var payload: [String: Any] = ["contents": contents]
        if let system = systemInstruction?.trimmingCharacters(in: .whitespacesAndNewlines),
           !system.isEmpty {
            payload["system_instruction"] = [
                "parts": [["text": system]]
            ]
        }

        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func endpointURL(modelName: String, streaming: Bool, apiKey: String) throws -> URL {
        let safeModel = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "gemini-3.5-flash-lite"
        let action = streaming ? "streamGenerateContent?alt=sse&key=\(apiKey)" : "generateContent?key=\(apiKey)"
        let raw = "https://generativelanguage.googleapis.com/v1beta/models/\(safeModel):\(action)"
        guard let url = URL(string: raw) else {
            throw AIServiceError.malformedResponse
        }
        return url
    }

    // MARK: - Network Execution

    private func performSingleRequest(
        apiKey: String,
        modelName: String,
        body: Data,
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String {
        let url = try endpointURL(modelName: modelName, streaming: options.preferStreaming, apiKey: apiKey)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = options.timeoutSeconds
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(options.preferStreaming ? "text/event-stream, application/json" : "application/json", forHTTPHeaderField: "Accept")
        request.httpBody = body

        onEvent(.waitingForServer)

        if options.preferStreaming {
            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AIServiceError.malformedResponse
            }

            if (200..<300).contains(http.statusCode) {
                let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
                if contentType.contains("text/event-stream") {
                    return try await consumeSSEStream(bytes: bytes, onEvent: onEvent)
                }
            }

            var collected = Data()
            for try await byte in bytes {
                try Task.checkCancellation()
                collected.append(byte)
            }
            return try decodeStandardResponse(data: collected, http: http, onEvent: onEvent)
        } else {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AIServiceError.malformedResponse
            }
            return try decodeStandardResponse(data: data, http: http, onEvent: onEvent)
        }
    }

    private func consumeSSEStream(
        bytes: URLSession.AsyncBytes,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String {
        var accumulated = ""
        for try await line in bytes.lines {
            try Task.checkCancellation()
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.hasPrefix("data:") else { continue }
            let jsonStr = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if jsonStr == "[DONE]" { break }
            guard let data = jsonStr.data(using: .utf8) else { continue }
            if let chunkText = extractText(fromResponseData: data), !chunkText.isEmpty {
                accumulated += chunkText
                onEvent(.receivingChunk(accumulated))
            }
        }
        guard !accumulated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyResponse
        }
        return accumulated
    }

    private func decodeStandardResponse(
        data: Data,
        http: HTTPURLResponse,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) throws -> String {
        guard (200..<300).contains(http.statusCode) else {
            let message = extractErrorMessage(from: data) ?? "API error (HTTP \(http.statusCode))."
            throw AIServiceError.serverError(statusCode: http.statusCode, message: message)
        }

        guard let text = extractText(fromResponseData: data) else {
            throw AIServiceError.malformedResponse
        }
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw AIServiceError.emptyResponse
        }

        onEvent(.receivingChunk(text))
        return text
    }

    private func extractText(fromResponseData data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            return nil
        }
        let texts = parts.compactMap { $0["text"] as? String }
        return texts.joined()
    }

    private func extractErrorMessage(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let err = root["error"] as? [String: Any] else {
            return nil
        }
        return err["message"] as? String
    }

    func trimHistory(_ history: [AIHistoryMessage], maxMessages: Int, maxCharacters: Int) -> [AIHistoryMessage] {
        guard maxMessages > 0, maxCharacters > 0, !history.isEmpty else { return [] }
        let suffix = Array(history.suffix(maxMessages))
        var result: [AIHistoryMessage] = []
        var totalChars = 0
        for item in suffix.reversed() {
            let len = item.content.count
            if totalChars + len > maxCharacters && !result.isEmpty {
                break
            }
            result.append(item)
            totalChars += len
        }
        return result.reversed()
    }

    private func mapURLError(_ error: URLError) -> AIServiceError {
        switch error.code {
        case .cancelled:
            return .cancelled
        case .timedOut:
            return .timeout
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
            return .offline
        default:
            return .networkFailure(error.localizedDescription)
        }
    }
}
