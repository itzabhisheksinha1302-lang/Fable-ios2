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
        let bodyData: Data
        if options.providerKind == .openAICompatible {
            bodyData = try buildOpenAIRequestBody(
                modelName: options.modelName,
                prompt: prompt,
                images: images,
                history: trimmedHistory,
                systemInstruction: options.systemInstruction,
                stream: options.providerKind == .gemini ? options.preferStreaming : false
            )
        } else {
            bodyData = try buildRequestBody(
                prompt: prompt,
                images: images,
                history: trimmedHistory,
                systemInstruction: options.systemInstruction,
                enableGoogleSearch: options.enableGoogleSearch
            )
        }

        var lastError: Error = AIServiceError.networkFailure("Unknown failure")
        let fallbackModels = options.providerKind == .gemini
            ? [options.modelName, "gemini-3.8-flash", "gemini-3.5-flash-lite"]
            : [options.modelName]
        let attempts = max(fallbackModels.count, options.maxRetries + 1)

        for attempt in 0..<attempts {
            try Task.checkCancellation()
            onEvent(.requestStarted)

            do {
                let reply = try await performSingleRequest(
                    apiKey: apiKey,
                    modelName: fallbackModels[min(attempt, fallbackModels.count - 1)],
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


    func fetchLiveModels(apiKey: String, providerKind: AIProviderKind, customBaseURL: String) async throws -> [String] {
        guard networkMonitor.isOnline else { throw AIServiceError.offline }
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)

        let url: URL
        var request: URLRequest
        if providerKind == .openAICompatible {
            var base = customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if base.hasSuffix("/chat/completions") {
                base = String(base.dropLast("/chat/completions".count))
            } else if base.hasSuffix("/completions") {
                base = String(base.dropLast("/completions".count))
            }
            if base.hasSuffix("/") { base.removeLast() }
            let modelsRaw = base.hasSuffix("/models") ? base : "\(base)/models"
            guard let u = URL(string: modelsRaw) else { throw AIServiceError.malformedResponse }
            url = u
            request = URLRequest(url: url)
            if !trimmedKey.isEmpty {
                request.setValue("Bearer \(trimmedKey)", forHTTPHeaderField: "Authorization")
            }
        } else {
            guard !trimmedKey.isEmpty else { throw AIServiceError.apiKeyNotConfigured }
            guard let u = URL(string: "https://generativelanguage.googleapis.com/v1beta/models?key=\(trimmedKey)") else {
                throw AIServiceError.malformedResponse
            }
            url = u
            request = URLRequest(url: url)
        }
        request.timeoutInterval = 20

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let msg = extractErrorMessage(from: data) ?? "Failed to load models."
            let code = (response as? HTTPURLResponse)?.statusCode ?? 500
            throw AIServiceError.serverError(statusCode: code, message: msg)
        }

        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw AIServiceError.malformedResponse
        }

        if providerKind == .openAICompatible, let list = root["data"] as? [[String: Any]] {
            let ids = list.compactMap { $0["id"] as? String }.sorted()
            return ids
        } else if let models = root["models"] as? [[String: Any]] {
            let ids: [String] = models.compactMap { item in
                guard let name = item["name"] as? String else { return nil }
                if let methods = item["supportedGenerationMethods"] as? [String],
                   !methods.contains("generateContent") {
                    return nil
                }
                return name.replacingOccurrences(of: "models/", with: "")
            }.sorted()
            return ids
        }
        return []
    }

    func generateImage(
        prompt: String,
        apiKey: String,
        providerKind: AIProviderKind = .gemini,
        timeoutSeconds: TimeInterval = 60
    ) async throws -> Data {
        guard networkMonitor.isOnline else { throw AIServiceError.offline }

        if providerKind == .openAICompatible {
            let encoded = prompt.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "art"
            guard let imgURL = URL(string: "https://image.pollinations.ai/prompt/\(encoded)?width=1024&height=1024&nologo=true") else {
                throw AIServiceError.malformedResponse
            }
            var req = URLRequest(url: imgURL)
            req.timeoutInterval = timeoutSeconds
            let (data, response) = try await session.data(for: req)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), !data.isEmpty else {
                throw AIServiceError.malformedResponse
            }
            return data
        }

        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else { throw AIServiceError.apiKeyNotConfigured }

        let url = try endpointURL(modelName: "gemini-2.5-flash-image", streaming: false, apiKey: trimmedKey)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeoutSeconds
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: Any] = [
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": ["responseModalities": ["TEXT", "IMAGE"]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw AIServiceError.malformedResponse }
        guard (200..<300).contains(http.statusCode) else {
            let msg = extractErrorMessage(from: data) ?? "Image generation failed (HTTP \(http.statusCode))."
            throw AIServiceError.serverError(statusCode: http.statusCode, message: msg)
        }

        if let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let candidates = root["candidates"] as? [[String: Any]],
           let content = candidates.first?["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]] {
            for part in parts {
                if let inlineData = (part["inlineData"] as? [String: Any]) ?? (part["inline_data"] as? [String: Any]),
                   let b64 = inlineData["data"] as? String,
                   let imgData = Data(base64Encoded: b64) {
                    return imgData
                }
            }
        }
        throw AIServiceError.malformedResponse
    }

    // MARK: - Request Construction

    func buildOpenAIRequestBody(
        modelName: String,
        prompt: String,
        images: [AIImagePart],
        history: [AIHistoryMessage],
        systemInstruction: String?,
        stream: Bool
    ) throws -> Data {
        var messages: [[String: Any]] = []

        if let system = systemInstruction?.trimmingCharacters(in: .whitespacesAndNewlines),
           !system.isEmpty {
            messages.append([
                "role": "system",
                "content": system
            ])
        }

        for msg in history {
            let mappedRole = (msg.role == "model" || msg.role == "assistant") ? "assistant" : "user"
            messages.append([
                "role": mappedRole,
                "content": msg.content
            ])
        }

        if images.isEmpty {
            messages.append([
                "role": "user",
                "content": prompt
            ])
        } else {
            var contentParts: [[String: Any]] = [["type": "text", "text": prompt]]
            for img in images {
                contentParts.append([
                    "type": "image_url",
                    "image_url": [
                        "url": "data:\(img.mimeType);base64,\(img.data.base64EncodedString())"
                    ]
                ])
            }
            messages.append([
                "role": "user",
                "content": contentParts
            ])
        }

        let payload: [String: Any] = [
            "model": modelName.trimmingCharacters(in: .whitespacesAndNewlines),
            "messages": messages,
            "stream": stream
        ]
        return try JSONSerialization.data(withJSONObject: payload)
    }

    func buildRequestBody(
        prompt: String,
        images: [AIImagePart],
        history: [AIHistoryMessage],
        systemInstruction: String?,
        enableGoogleSearch: Bool = true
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

        var payload: [String: Any] = [
            "contents": contents
        ]
        if enableGoogleSearch {
            payload["tools"] = [["google_search": [:]]]
        }
        if let system = systemInstruction?.trimmingCharacters(in: .whitespacesAndNewlines),
           !system.isEmpty {
            payload["system_instruction"] = [
                "parts": [["text": system]]
            ]
        }

        return try JSONSerialization.data(withJSONObject: payload)
    }

    private func endpointURL(modelName: String, streaming: Bool, apiKey: String) throws -> URL {
        let safeModel = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "gemini-3.8-flash"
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
        let url: URL
        if options.providerKind == .openAICompatible {
            var rawURL = options.customBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if rawURL.hasSuffix("/") { rawURL.removeLast() }
            if !rawURL.isEmpty && !rawURL.hasSuffix("/chat/completions") && !rawURL.hasSuffix("/responses") {
                rawURL += "/chat/completions"
            }
            guard let customURL = URL(string: rawURL), !rawURL.isEmpty else {
                throw AIServiceError.malformedResponse
            }
            url = customURL
        } else {
            url = try endpointURL(modelName: modelName, streaming: options.preferStreaming, apiKey: apiKey)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = options.timeoutSeconds
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(options.preferStreaming ? "text/event-stream, application/json" : "application/json", forHTTPHeaderField: "Accept")
        if options.providerKind == .openAICompatible {
            request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = body

        onEvent(.waitingForServer)

        if options.preferStreaming && options.providerKind == .gemini {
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
            let sources = extractGroundingSources(fromResponseData: data)
            if !sources.isEmpty {
                onEvent(.receivedSources(sources))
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

        let sources = extractGroundingSources(fromResponseData: data)
        if !sources.isEmpty {
            onEvent(.receivedSources(sources))
        }
        onEvent(.receivingChunk(text))
        return text
    }

    private func extractGroundingSources(fromResponseData data: Data) -> [AISourceLink] {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = root["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let grounding = first["groundingMetadata"] as? [String: Any],
              let chunks = grounding["groundingChunks"] as? [[String: Any]] else {
            return []
        }
        var seen = Set<String>()
        var links: [AISourceLink] = []
        for chunk in chunks {
            if let web = chunk["web"] as? [String: Any],
               let uri = web["uri"] as? String,
               !uri.isEmpty,
               !seen.contains(uri) {
                seen.insert(uri)
                let host = URL(string: uri)?.host?.replacingOccurrences(of: "www.", with: "") ?? "Source"
                let title = (web["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanTitle = (title?.isEmpty == false) ? title! : host
                links.append(AISourceLink(title: cleanTitle, urlString: uri))
            }
        }
        return links
    }

    private func extractText(fromResponseData data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let candidates = root["candidates"] as? [[String: Any]],
           let first = candidates.first,
           let content = first["content"] as? [String: Any],
           let parts = content["parts"] as? [[String: Any]] {
            return parts.compactMap { $0["text"] as? String }.joined()
        }
        if let choices = root["choices"] as? [[String: Any]],
           let first = choices.first {
            if let delta = first["delta"] as? [String: Any],
               let text = delta["content"] as? String {
                return text
            }
            if let message = first["message"] as? [String: Any],
               let text = message["content"] as? String {
                return text
            }
        }
        return nil
    }

    private func extractErrorMessage(from data: Data) -> String? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let err = root["error"] as? [String: Any], let msg = err["message"] as? String {
            return msg
        }
        if let msg = root["message"] as? String {
            return msg
        }
        if let detailStr = root["detail"] as? String {
            return detailStr
        }
        if let detailArr = root["detail"] as? [[String: Any]],
           let firstMsg = detailArr.first?["msg"] as? String {
            return firstMsg
        }
        return nil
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
