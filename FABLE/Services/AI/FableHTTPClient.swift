import Foundation

/// Concrete HTTPS AI client implementing the provider-independent contract:
/// POST { "message": "...", "history": [ { "role": "user", "content": "..." } ] }
/// Response: { "reply": "..." } or SSE `data: {"delta": "..."}` / `data: {"reply": "..."}`.
final class FableHTTPClient: AIServiceProtocol {
    private let session: URLSession
    private let networkMonitor: NetworkMonitoring
    private let maxHistoryCharacters: Int

    init(
        session: URLSession = .shared,
        networkMonitor: NetworkMonitoring,
        maxHistoryCharacters: Int = 32_000
    ) {
        self.session = session
        self.networkMonitor = networkMonitor
        self.maxHistoryCharacters = maxHistoryCharacters
    }

    func sendMessage(
        prompt: String,
        history: [AIHistoryMessage],
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String {
        guard let endpointURL = options.endpointURL else {
            throw AIServiceError.endpointNotConfigured
        }
        guard isAllowedScheme(endpointURL) else {
            throw AIServiceError.insecureEndpoint
        }
        guard networkMonitor.isOnline else {
            throw AIServiceError.offline
        }

        let trimmedHistory = trimHistory(history, maxMessages: options.contextWindowLimit, maxCharacters: maxHistoryCharacters)
        let payload = AIRequestPayload(message: prompt, history: trimmedHistory)
        let bodyData = try JSONEncoder().encode(payload)

        var lastError: Error = AIServiceError.networkFailure("Unknown failure")
        let attempts = max(1, options.maxRetries + 1)

        for attempt in 0..<attempts {
            try Task.checkCancellation()
            onEvent(.requestStarted)

            do {
                let reply = try await performSingleRequest(
                    url: endpointURL,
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

            // Exponential backoff: 0.6s, 1.2s, ...
            let backoffNs = UInt64(600_000_000 * (1 << attempt))
            try await Task.sleep(nanoseconds: backoffNs)
        }

        throw lastError
    }

    func checkBackendHealth(endpointURL: URL, authToken: String?, timeoutSeconds: TimeInterval = 10) async -> Bool {
        guard isAllowedScheme(endpointURL), networkMonitor.isOnline else { return false }
        var components = URLComponents(url: endpointURL, resolvingAgainstBaseURL: false)
        components?.path = "/health"
        components?.query = nil
        guard let healthURL = components?.url else { return false }

        var request = URLRequest(url: healthURL)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutSeconds
        if let token = authToken, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        do {
            let (_, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return false }
            return (200..<300).contains(http.statusCode)
        } catch {
            return false
        }
    }

    // MARK: - Internal Helpers

    private func performSingleRequest(
        url: URL,
        body: Data,
        options: AIRequestOptions,
        onEvent: @escaping @Sendable (AILifecycleEvent) -> Void
    ) async throws -> String {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = options.timeoutSeconds
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(
            options.preferStreaming ? "text/event-stream, application/json" : "application/json",
            forHTTPHeaderField: "Accept"
        )
        if let token = options.authToken, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body

        onEvent(.waitingForServer)

        if options.preferStreaming {
            let (bytes, response) = try await session.bytes(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw AIServiceError.malformedResponse
            }

            let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            if (200..<300).contains(http.statusCode), contentType.contains("text/event-stream") {
                return try await consumeSSEStream(bytes: bytes, onEvent: onEvent)
            }

            // Collect body for standard JSON response or error body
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
            let payloadStr = trimmed.dropFirst(5).trimmingCharacters(in: .whitespaces)
            if payloadStr == "[DONE]" { break }
            guard let data = payloadStr.data(using: .utf8) else { continue }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let delta = json["delta"] as? String, !delta.isEmpty {
                    accumulated += delta
                    onEvent(.receivingChunk(accumulated))
                } else if let reply = json["reply"] as? String, !reply.isEmpty {
                    accumulated = reply
                    onEvent(.receivingChunk(accumulated))
                }
            }
        }
        let finalReply = accumulated.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !finalReply.isEmpty else {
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
            let parsedError = try? JSONDecoder().decode(AIErrorPayload.self, from: data)
            throw AIServiceError.serverError(
                statusCode: http.statusCode,
                message: parsedError?.error ?? "Server returned HTTP \(http.statusCode)."
            )
        }

        guard let decoded = try? JSONDecoder().decode(AIResponsePayload.self, from: data) else {
            throw AIServiceError.malformedResponse
        }

        let trimmed = decoded.reply.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw AIServiceError.emptyResponse
        }

        onEvent(.receivingChunk(decoded.reply))
        return decoded.reply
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

    private func isAllowedScheme(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        if scheme == "https" { return true }
        #if DEBUG
        if scheme == "http", let host = url.host, (host == "localhost" || host == "127.0.0.1") {
            return true
        }
        #endif
        return false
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
