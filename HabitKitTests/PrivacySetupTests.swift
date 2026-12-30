//
//  PrivacySetupTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Privacy setup")
struct PrivacySetupTests {
    private func settings(ai: Bool) -> SettingsViewModel {
        SettingsViewModel(store: SwiftDataBackupStore(container: try! HabitStore.makeInMemoryContainer()),
                          autoBackup: nil, permission: FakeNotificationPermission(), isSuggestionsAvailable: ai)
    }

    @Test("Privacy text mentions AI only when AI is on")
    func privacyText() {
        let off = settings(ai: false).privacyText
        #expect(!off.contains("AI"))
        #expect(off.contains("no tracking"))
        let on = settings(ai: true).privacyText
        #expect(on.contains("your goal, your habit names and how often you did them are sent to our server and to OpenAI"))
        #expect(on.contains("A random ID is used for the daily limit."))
        #expect(on.contains("Notes are never sent."))
    }

    @Test("The built app carries the privacy manifest")
    func appManifest() throws {
        let url = try #require(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let manifest = try #require(NSDictionary(contentsOf: url) as? [String: Any])
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)

        let apis = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        #expect(apis.count == 1)
        #expect(apis.first?["NSPrivacyAccessedAPIType"] as? String == "NSPrivacyAccessedAPICategoryUserDefaults")
        #expect(apis.first?["NSPrivacyAccessedAPITypeReasons"] as? [String] == ["CA92.1"])

        let collected = try #require(manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        #expect(Set(collected.compactMap { $0["NSPrivacyCollectedDataType"] as? String })
                == ["NSPrivacyCollectedDataTypeOtherUserContent", "NSPrivacyCollectedDataTypeDeviceID"])
        #expect(collected.allSatisfy { $0["NSPrivacyCollectedDataTypeTracking"] as? Bool == false })
        #expect(collected.allSatisfy { $0["NSPrivacyCollectedDataTypeLinked"] as? Bool == true })
        #expect(collected.allSatisfy {
            $0["NSPrivacyCollectedDataTypePurposes"] as? [String] == ["NSPrivacyCollectedDataTypePurposeAppFunctionality"]
        })
    }

    @Test("The widget carries its own privacy manifest")
    func widgetManifest() throws {
        let widget = try #require(Bundle.main.builtInPlugInsURL?.appending(path: "HabitKitWidgetsExtension.appex"))
        let manifest = try #require(NSDictionary(contentsOf: widget.appending(path: "PrivacyInfo.xcprivacy")) as? [String: Any])
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyAccessedAPITypes"] as? [Any])?.isEmpty == true)
    }

    @Test("Encryption is declared exempt")
    func encryptionKey() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "ITSAppUsesNonExemptEncryption") as? Bool == false)
    }
}
