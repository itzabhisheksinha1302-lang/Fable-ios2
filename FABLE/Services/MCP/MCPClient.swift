import Foundation

struct MCPToolInfo: Codable, Equatable {
    let name: String
    let description: String
}

struct MCPConnectionResult {
    let serverName: String
    let tools: [MCPToolInfo]
}

enum MCPClientError: LocalizedError {
    case invalidURL
    case httpError(Int, String)
    case invalidResponse

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid MCP server URL. Use https://..."
        case .httpError(let code, let detail):
            return "MCP server returned HTTP \(code)\(detail.isEmpty ? "" : ": \(detail)")"
        case .invalidResponse:
            return "Server did not return a valid MCP JSON-RPC response."
        }
    }
}

/// Real Model Context Protocol (MCP) JSON-RPC 2.0 HTTP/SSE client for iOS 15+.
enum MCPClient {
    static func connectAndListTools(serverURLString: String, bearerToken: String? = nil) async throws -> MCPConnectionResult {
        guard let url = URL(string: serverURLString.trimmingCharacters(in: .whitespacesAndNewlines)),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            throw MCPClientError.invalidURL
        }

        // 1. JSON-RPC 2.0 initialize handshake
        let initPayload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": 1,
            "method": "initialize",
            "params": [
                "protocolVersion": "2024-11-05",
                "capabilities": [:],
                "clientInfo": [
                    "name": "FABLE-iOS",
                    "version": "1.0.0"
                ]
            ]
        ]

        let (initObj, sessionId) = try await postJSONRPC(url: url, payload: initPayload, bearerToken: bearerToken, sessionId: nil)
        let resultDict = initObj["result"] as? [String: Any]
        let serverInfo = resultDict?["serverInfo"] as? [String: Any]
        let serverName = (serverInfo?["name"] as? String) ?? url.host ?? "MCP Server"

        // 2. Send notifications/initialized (best-effort)
        let notifyPayload: [String: Any] = [
            "jsonrpc": "2.0",
            "method": "notifications/initialized"
        ]
        _ = try? await postJSONRPC(url: url, payload: notifyPayload, bearerToken: bearerToken, sessionId: sessionId)

        // 3. Request tools/list
        let toolsPayload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": 2,
            "method": "tools/list",
            "params": [:]
        ]
        let (toolsObj, _) = try await postJSONRPC(url: url, payload: toolsPayload, bearerToken: bearerToken, sessionId: sessionId)
        let toolsResult = toolsObj["result"] as? [String: Any]
        let rawTools = toolsResult?["tools"] as? [[String: Any]] ?? []

        let tools = rawTools.compactMap { item -> MCPToolInfo? in
            guard let name = item["name"] as? String else { return nil }
            let desc = (item["description"] as? String) ?? ""
            return MCPToolInfo(name: name, description: desc)
        }

        return MCPConnectionResult(serverName: serverName, tools: tools)
    }

    private static func postJSONRPC(
        url: URL,
        payload: [String: Any],
        bearerToken: String?,
        sessionId: String?
    ) async throws -> ([String: Any], String?) {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/event-stream", forHTTPHeaderField: "Accept")
        if let token = bearerToken?.trimmingCharacters(in: .whitespacesAndNewlines), !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let sessionId, !sessionId.isEmpty {
            request.setValue(sessionId, forHTTPHeaderField: "Mcp-Session-Id")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw MCPClientError.invalidResponse
        }
        let nextSessionId = http.value(forHTTPHeaderField: "Mcp-Session-Id") ?? sessionId
        guard (200..<300).contains(http.statusCode) else {
            let bodyText = String(data: data, encoding: .utf8) ?? ""
            throw MCPClientError.httpError(http.statusCode, String(bodyText.prefix(120)))
        }

        if data.isEmpty {
            return ([:], nextSessionId)
        }

        // Handle plain JSON or SSE "data: {...}" stream
        if let direct = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return (direct, nextSessionId)
        }
        if let text = String(data: data, encoding: .utf8) {
            for line in text.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                if trimmed.hasPrefix("data:") {
                    let jsonPart = trimmed.dropFirst(5).trimmingCharacters(in: .whitespacesAndNewlines)
                    if let jData = jsonPart.data(using: .utf8),
                       let obj = try? JSONSerialization.jsonObject(with: jData) as? [String: Any] {
                        return (obj, nextSessionId)
                    }
                }
            }
        }

        throw MCPClientError.invalidResponse
    }
}
