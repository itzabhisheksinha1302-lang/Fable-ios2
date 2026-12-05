import XCTest
@testable import FABLE

private final class InMemoryKeychain: KeychainStoring {
    private var storage: [String: String] = [:]
    func save(_ value: String, forAccount account: String) -> Bool {
        storage[account] = value
        return true
    }
    func read(forAccount account: String) -> String? { storage[account] }
    func delete(forAccount account: String) -> Bool {
        storage.removeValue(forKey: account)
        return true
    }
}

final class SettingsStoreTests: XCTestCase {
    private var suiteName: String!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        suiteName = "fable.settings.tests.\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testSettingsPersistAcrossInstances() throws {
        let keychain = InMemoryKeychain()
        let store1 = SettingsStore(defaults: defaults, keychain: keychain, infoDictionaryProvider: { [:] })
        store1.completeOnboarding(withName: "Abhishek")
        try store1.updateEndpoint("https://ai.fable.example/v1/chat")
        store1.updateContextWindowLimit(32)
        store1.updateRequestTimeout(90)

        let store2 = SettingsStore(defaults: defaults, keychain: keychain, infoDictionaryProvider: { [:] })
        XCTAssertTrue(store2.settings.hasCompletedOnboarding)
        XCTAssertEqual(store2.settings.userName, "Abhishek")
        XCTAssertEqual(store2.resolvedEndpointURL?.absoluteString, "https://ai.fable.example/v1/chat")
        XCTAssertEqual(store2.settings.contextWindowLimit, 32)
        XCTAssertEqual(store2.settings.requestTimeoutSeconds, 90)
    }

    func testInsecureRemoteHTTPRejected() {
        let store = SettingsStore(defaults: defaults, keychain: InMemoryKeychain(), infoDictionaryProvider: { [:] })
        XCTAssertThrowsError(try store.updateEndpoint("http://remote.example.com/v1/chat")) { error in
            XCTAssertEqual(error as? EndpointValidationError, .insecureScheme)
        }
    }
}
