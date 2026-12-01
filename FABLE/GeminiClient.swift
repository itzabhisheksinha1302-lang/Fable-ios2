import Foundation

struct GeminiClient {
    enum ClientError: LocalizedError {
        case missingKey, badResponse, api(String)
        var errorDescription: String? {
            switch self {
            case .missingKey: return "Add your Gemini API key in Settings."
            case .badResponse: return "Gemini returned an unexpected response."
            case .api(let message): return message
            }
        }
    }
    func reply(to prompt: String, apiKey: String) async throws -> String {
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else { throw ClientError.missingKey }
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=\(key)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60
        request.httpBody = try JSONSerialization.data(withJSONObject: [
            "contents": [["role": "user", "parts": [["text": prompt]]]],
            "generationConfig": ["maxOutputTokens": 2048]
        ])
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ClientError.badResponse }
        guard (200..<300).contains(http.statusCode) else {
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let error = json?["error"] as? [String: Any]
            throw ClientError.api(error?["message"] as? String ?? "Gemini request failed (HTTP \(http.statusCode)). Check API access and quota.")
        }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else { throw ClientError.badResponse }
        let answer = parts.compactMap { $0["text"] as? String }.joined(separator: "\n")
        guard !answer.isEmpty else { throw ClientError.badResponse }
        return answer
    }
}
