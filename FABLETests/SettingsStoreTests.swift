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

    func testSettingsAndAPIKeyPersistAcrossInstances() {
        let keychain = InMemoryKeychain()
        let store1 = SettingsStore(defaults: defaults, keychain: keychain)
        store1.completeOnboarding(withName: "Abhishek")
        store1.updateAPIKey("AIzaTestKey123")
        store1.updateGeminiModel("gemini-2.5-pro")
        store1.updateResponseFontStyle(.sfPro)
        store1.updateContextWindowLimit(32)
        store1.updateRequestTimeout(90)
        store1.markPluginInstalled("notion")

        let store2 = SettingsStore(defaults: defaults, keychain: keychain)
        XCTAssertTrue(store2.settings.hasCompletedOnboarding)
        XCTAssertEqual(store2.settings.userName, "Abhishek")
        XCTAssertTrue(store2.hasAPIKeyConfigured)
        XCTAssertEqual(store2.geminiAPIKey, "AIzaTestKey123")
        XCTAssertEqual(store2.settings.geminiModel, "gemini-2.5-pro")
        XCTAssertEqual(store2.settings.responseFontStyle, .sfPro)
        XCTAssertEqual(store2.settings.contextWindowLimit, 32)
        XCTAssertEqual(store2.settings.requestTimeoutSeconds, 90)
        XCTAssertTrue(store2.settings.installedPluginIds.contains("notion"))
    }
}
