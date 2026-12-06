import XCTest
import Combine
@testable import FABLE

private final class StubNetworkMonitor: NetworkMonitoring {
    var isOnline: Bool
    var connectionKind: NetworkConnectionKind { isOnline ? .wifi : .offline }
    var isOnlinePublisher: AnyPublisher<Bool, Never> { Just(isOnline).eraseToAnyPublisher() }

    init(isOnline: Bool) { self.isOnline = isOnline }
}

private final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

final class GeminiAPIClientTests: XCTestCase {
    private var session: URLSession!
    private let dummyURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent")!

    override func setUp() {
        super.setUp()
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [MockURLProtocol.self]
        session = URLSession(configuration: config)
    }

    override func tearDown() {
        MockURLProtocol.requestHandler = nil
        session = nil
        super.tearDown()
    }

    func testSuccessfulJSONResponse() async throws {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(url: self.dummyURL, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            let payload = #"{"candidates":[{"content":{"parts":[{"text":"Hello from Gemini mock"}]}}]}"#
            return (response, Data(payload.utf8))
        }

        let client = GeminiAPIClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        let options = AIRequestOptions(apiKey: "test-key", preferStreaming: false, maxRetries: 0)
        let reply = try await client.sendMessage(
            prompt: "Hello",
            images: [],
            history: [AIHistoryMessage(role: "user", content: "Prev")],
            options: options,
            onEvent: { _ in }
        )
        XCTAssertEqual(reply, "Hello from Gemini mock")
    }

    func testEmptyAPIKeyThrowsNotConfigured() async {
        let client = GeminiAPIClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                images: [],
                history: [],
                options: AIRequestOptions(apiKey: "", preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected apiKeyNotConfigured")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .apiKeyNotConfigured)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testOfflineShortCircuits() async {
        let client = GeminiAPIClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: false))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                images: [],
                history: [],
                options: AIRequestOptions(apiKey: "test-key", preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected offline error")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .offline)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    @MainActor\n    func testNestedJSONBlockStripsCleanlyWithoutTrailingBraces() {
        let raw = """
        Hello
        [FABLE_CARDS: {"heading":"Tech","items":[{"icon":"sparkles","title":"A","detail":"B"}]}]
        Done
        """
        let parsed = ChatViewModel.parseStructuredBlocks(from: raw)
        XCTAssertFalse(parsed.cleanText.contains("}]"))
        XCTAssertEqual(parsed.infoGroup?.items.first?.title, "A")
    }

    @MainActor\n    func testStructuredChartAndChoicesParsing() {
        let raw = """
        Here is your breakdown:
        [FABLE_CHART: {"title":"Weekly Focus","subtitle":"Hours","kind":"bar","points":[{"label":"Mon","value":4},{"label":"Tue","value":6}]}]
        [FABLE_CHOICES: {"prompt":"Next step?","options":["Export","Continue"]}]
        """
        let parsed = ChatViewModel.parseStructuredBlocks(from: raw)
        XCTAssertEqual(parsed.cleanText, "Here is your breakdown:")
        XCTAssertEqual(parsed.chart?.title, "Weekly Focus")
        XCTAssertEqual(parsed.chart?.points.count, 2)
        XCTAssertEqual(parsed.choices?.prompt, "Next step?")
        XCTAssertEqual(parsed.choices?.options, ["Export", "Continue"])
    }

    func testOpenAICompatibleRequestUsesMessagesAndModel() throws {
        let client = GeminiAPIClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        let data = try client.buildOpenAIRequestBody(
            modelName: "mistral-small-latest",
            prompt: "Hi",
            images: [],
            history: [AIHistoryMessage(role: "model", content: "Previous reply")],
            systemInstruction: "Be concise.",
            stream: false
        )
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        XCTAssertEqual(json?["model"] as? String, "mistral-small-latest")
        XCTAssertNil(json?["contents"])
        let messages = json?["messages"] as? [[String: Any]]
        XCTAssertEqual(messages?.count, 3)
        XCTAssertEqual(messages?.first?["role"] as? String, "system")
        XCTAssertEqual(messages?[1]["role"] as? String, "assistant")
        XCTAssertEqual(messages?.last?["role"] as? String, "user")
    }

}
