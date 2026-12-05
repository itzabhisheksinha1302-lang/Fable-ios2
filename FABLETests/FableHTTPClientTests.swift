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

final class FableHTTPClientTests: XCTestCase {
    private var session: URLSession!
    private let endpoint = URL(string: "https://mock.fable.local/v1/chat")!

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
        MockURLProtocol.requestHandler = { request in
            let body = try XCTUnwrap(request.httpBody)
            let decoded = try JSONDecoder().decode(AIRequestPayload.self, from: body)
            XCTAssertEqual(decoded.message, "Hello Fable")
            XCTAssertEqual(decoded.history.count, 1)

            let response = HTTPURLResponse(url: self.endpoint, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            let data = Data(#"{"reply":"Hello from mock server"}"#.utf8)
            return (response, data)
        }

        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        let options = AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0)
        let reply = try await client.sendMessage(
            prompt: "Hello Fable",
            history: [AIHistoryMessage(role: "user", content: "Prev")],
            options: options,
            onEvent: { _ in }
        )
        XCTAssertEqual(reply, "Hello from mock server")
    }

    func testEmptyResponseThrowsEmptyResponseError() async {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(url: self.endpoint, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, Data(#"{"reply":"   "}"#.utf8))
        }

        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                history: [],
                options: AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected emptyResponse error")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .emptyResponse)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testMalformedJSONThrowsMalformedResponse() async {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(url: self.endpoint, statusCode: 200, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, Data("not-valid-json".utf8))
        }

        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                history: [],
                options: AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected malformedResponse")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .malformedResponse)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testServerErrorReturnsStatusCodeAndMessage() async {
        MockURLProtocol.requestHandler = { _ in
            let response = HTTPURLResponse(url: self.endpoint, statusCode: 503, httpVersion: nil, headerFields: ["Content-Type": "application/json"])!
            return (response, Data(#"{"error":"Model worker busy"}"#.utf8))
        }

        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                history: [],
                options: AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected serverError")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .serverError(statusCode: 503, message: "Model worker busy"))
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testTimeoutMapsToTimeoutError() async {
        MockURLProtocol.requestHandler = { _ in
            throw URLError(.timedOut)
        }

        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                history: [],
                options: AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected timeout")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .timeout)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testOfflineStateShortCircuitsWithoutNetworkCall() async {
        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: false))
        do {
            _ = try await client.sendMessage(
                prompt: "Hi",
                history: [],
                options: AIRequestOptions(endpointURL: endpoint, preferStreaming: false, maxRetries: 0),
                onEvent: { _ in }
            )
            XCTFail("Expected offline error")
        } catch let error as AIServiceError {
            XCTAssertEqual(error, .offline)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testLargeConversationContextIsTrimmed() {
        let client = FableHTTPClient(session: session, networkMonitor: StubNetworkMonitor(isOnline: true))
        let history = (0..<50).map { AIHistoryMessage(role: $0 % 2 == 0 ? "user" : "assistant", content: "Message \($0)") }
        let trimmed = client.trimHistory(history, maxMessages: 10, maxCharacters: 1000)
        XCTAssertEqual(trimmed.count, 10)
        XCTAssertEqual(trimmed.first?.content, "Message 40")
        XCTAssertEqual(trimmed.last?.content, "Message 49")
    }
}
