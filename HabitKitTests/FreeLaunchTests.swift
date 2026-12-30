//
//  FreeLaunchTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
@testable import HabitKit

@MainActor
@Suite("Free launch")
struct FreeLaunchTests {

    @Test("Pro off: onboarding allows every preset")
    func onboardingWithoutLimit() {
        let viewModel = OnboardingViewModel(
            store: InMemoryOnboardingStore(isCompleted: false),
            addHabitUseCase: AddHabitUseCase(repository: FakeHabitRepository(), entitlements: FakeEntitlementService(),
                                             proEnabled: false))
        HabitPreset.all.forEach(viewModel.toggle)
        #expect(viewModel.selected.count == HabitPreset.all.count)
    }

    @Test("Install ID is a random UUID that is kept")
    func installIDIsKept() throws {
        let defaults = try #require(UserDefaults(suiteName: "InstallIDTests-\(UUID().uuidString)"))
        let first = InstallID.current(in: defaults)
        #expect(UUID(uuidString: first) != nil)
        #expect(InstallID.current(in: defaults) == first)

        let other = try #require(UserDefaults(suiteName: "InstallIDTests-\(UUID().uuidString)"))
        #expect(InstallID.current(in: other) != first)
    }

    @Test("Install ID does not go into the backup file")
    func installIDNotInBackup() async throws {
        let id = InstallID.current()
        let container = try HabitStore.makeInMemoryContainer()
        try await SwiftDataHabitRepository(container: container)
            .saveHabit(Habit(name: "Walk", icon: "figure.walk", color: .green))
        let store = SwiftDataBackupStore(container: container)
        let json = try #require(String(data: try await store.snapshot(now: .now).encoded(), encoding: .utf8))
        #expect(json.contains("Walk"))
        #expect(!json.contains(id))
    }

    @Test("Release uses the live backend over HTTPS; Debug stays on localhost")
    func releaseBackend() throws {
        let config = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Config")
        let release = try #require(NSDictionary(contentsOf: config.appending(path: "Release-Info.plist")) as? [String: Any])
        #expect(AppConfig.resolveBaseURL(environment: [:], info: release)
                == URL(string: "https://habitkit-fastapi-production.up.railway.app"))
        let debug = try #require(NSDictionary(contentsOf: config.appending(path: "Debug-Info.plist")) as? [String: Any])
        #expect(AppConfig.resolveBaseURL(environment: [:], info: debug) == URL(string: "http://localhost:8000"))
    }

    @Test("Both configurations have an https privacy policy address")
    func privacyPolicyURL() throws {
        let config = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "Config")
        for name in ["Debug-Info.plist", "Release-Info.plist"] {
            let info = try #require(NSDictionary(contentsOf: config.appending(path: name)) as? [String: Any])
            let url = try #require(AppConfig.url(info: info, key: "PrivacyPolicyURL"), "\(name)")
            #expect(url.scheme == "https")
        }
    }
}
