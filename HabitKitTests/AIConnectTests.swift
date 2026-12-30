//
//  AIConnectTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

// Hiçbiri gerçek sunucuya gitmez: sahte servis ya da URLProtocol stub'ı.

@MainActor
@Suite("AI consent")
struct AIConsentTests {
    private func makeViewModel(service: HabitSuggestionService, consent: AIConsentStore) -> SuggestionsViewModel {
        SuggestionsViewModel(service: service,
                             addHabitUseCase: AddHabitUseCase(repository: FakeHabitRepository(),
                                                              entitlements: FakeEntitlementService()),
                             consent: consent)
    }

    @Test("Without consent no request is sent")
    func noConsentNoRequest() async {
        let fake = FakeHabitSuggestionService()
        let consent = AIConsent(defaults: nil)
        let gated = ConsentGatedSuggestionService(base: fake, consent: consent)
        let viewModel = makeViewModel(service: gated, consent: consent)

        #expect(viewModel.needsConsent)
        await viewModel.fetch().value
        await #expect(throws: HabitSuggestionError.consentRequired) {
            try await gated.suggestions(for: HabitSuggestionRequest(count: 3, goal: nil, language: "en", habits: []))
        }
        #expect(fake.requests.isEmpty)
        #expect(viewModel.state == .idle)
    }

    @Test("Allow sends requests; turning the Settings switch off stops them")
    func revokeStops() async {
        let fake = FakeHabitSuggestionService()
        let consent = AIConsent(defaults: nil)
        let viewModel = makeViewModel(service: ConsentGatedSuggestionService(base: fake, consent: consent),
                                      consent: consent)
        viewModel.allowAI()
        await viewModel.fetch().value
        #expect(fake.requests.count == 1)

        let settings = SettingsViewModel(store: SwiftDataBackupStore(container: try! HabitStore.makeInMemoryContainer()),
                                         autoBackup: nil, permission: FakeNotificationPermission(),
                                         isSuggestionsAvailable: true, aiConsent: consent)
        #expect(settings.isAIAllowed)
        settings.isAIAllowed = false

        #expect(viewModel.needsConsent)
        await viewModel.fetch().value
        #expect(fake.requests.count == 1)
    }

    @Test("Consent is kept in UserDefaults")
    func consentPersists() throws {
        let defaults = try #require(UserDefaults(suiteName: "AIConsentTests-\(UUID().uuidString)"))
        #expect(!AIConsent(defaults: defaults).isAllowed)
        AIConsent(defaults: defaults).isAllowed = true
        #expect(AIConsent(defaults: defaults).isAllowed)
    }

    @Test("The view model sends the habit summaries, language and goal")
    func viewModelSendsHabits() async {
        let fake = FakeHabitSuggestionService()
        let today = CalendarDay(year: 2026, month: 12, day: 30)
        let habit = Habit(name: "Walk", details: "secret note", icon: "figure.walk", color: .green,
                          createdAt: today.adding(days: -30).date(), completedDays: [today])
        let viewModel = SuggestionsViewModel(
            service: fake,
            addHabitUseCase: AddHabitUseCase(repository: FakeHabitRepository(), entitlements: FakeEntitlementService()),
            consent: AIConsent(defaults: nil, initial: true),
            loadHabits: { [habit] }, now: { today.date().addingTimeInterval(3600) }, language: "tr")
        viewModel.goal = "Sleep"
        await viewModel.fetch().value
        #expect(fake.requests.first == HabitSuggestionRequest(
            count: 3, goal: "Sleep", language: "tr",
            habits: [HabitActivity(name: "Walk", completedDays: 1, totalDays: 7)]))
    }

    @Test("support_message replaces the suggestions")
    func supportState() async {
        let fake = FakeHabitSuggestionService()
        fake.supportMessage = "Talk to someone you trust."
        let viewModel = makeViewModel(service: fake, consent: AIConsent(defaults: nil, initial: true))
        await viewModel.fetch().value
        #expect(viewModel.state == .support("Talk to someone you trust."))
        #expect(viewModel.failureMessage == nil)
    }

    @Test("Request timeout is 80 seconds")
    func timeout() {
        #expect(RemoteHabitSuggestionService.timeout == 80)
        let session = RemoteHabitSuggestionService.makeSession()
        #expect(session.configuration.timeoutIntervalForRequest == 80)
    }

    @Test("Source label shows the domain as a link")
    func sourceLabel() throws {
        let url = try #require(URL(string: "https://www.cdc.gov/sleep/"))
        let text = try #require(SuggestionCard.sourcesText([url]))
        #expect(String(text.characters) == "Source: cdc.gov")
        #expect(text.runs.contains { $0.link == url })
        #expect(SuggestionCard.sourcesText([]) == nil)
    }
}

@Suite("Habit activity for AI")
struct HabitActivityTests {
    private let today = CalendarDay(year: 2026, month: 12, day: 30)
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
    private var now: Date { today.date(timeZone: calendar.timeZone).addingTimeInterval(12 * 3600) }

    private func habit(_ name: String, createdDaysAgo: Int = 60, done: [Int] = [], goal: HabitGoal = .everyDay,
                       pauses: [PausePeriod] = [], archived: Bool = false) -> Habit {
        Habit(name: name, icon: "star.fill", color: .blue,
              createdAt: today.adding(days: -createdDaysAgo).date(timeZone: calendar.timeZone),
              completedDays: Set(done.map { today.adding(days: -$0) }), goal: goal, pauses: pauses,
              archivedOn: archived ? today.adding(days: -1) : nil)
    }

    private func summaries(_ habits: [Habit]) -> [HabitActivity] {
        HabitActivity.summaries(of: habits, today: now, calendar: calendar)
    }

    @Test("Daily: last 7 days, days before tracking started don't count")
    func daily() {
        let result = summaries([
            habit("Old", done: [0, 2, 6, 7, 20]),
            habit("New", createdDaysAgo: 2, done: [0, 1])
        ])
        #expect(result == [
            HabitActivity(name: "Old", completedDays: 3, totalDays: 7),
            HabitActivity(name: "New", completedDays: 2, totalDays: 3)
        ])
    }

    @Test("Weekly goal: completed is capped at the target, total is the target")
    func weekly() {
        let result = summaries([
            habit("Gym", done: [0, 1, 2, 3, 4], goal: .timesPerWeek(3)),
            habit("Swim", done: [1, 10], goal: .timesPerWeek(2))
        ])
        #expect(result == [
            HabitActivity(name: "Gym", completedDays: 3, totalDays: 3),
            HabitActivity(name: "Swim", completedDays: 1, totalDays: 2)
        ])
    }

    @Test("Paused is 0/0, archived is left out")
    func pausedAndArchived() {
        let result = summaries([
            habit("Paused", done: [3], pauses: [PausePeriod(start: today.adding(days: -2), end: nil)]),
            habit("Archived", done: [3], archived: true)
        ])
        #expect(result == [HabitActivity(name: "Paused", completedDays: 0, totalDays: 0)])
    }

    @Test("Name limit counts Unicode scalars like the server, without splitting emoji")
    func nameLimitCountsScalars() throws {
        let family = "👨‍👩‍👧‍👦" // 1 Character, 7 scalars
        let name = try #require(summaries([habit(String(repeating: family, count: 20))]).first?.name)
        #expect(name.unicodeScalars.count == 98)
        #expect(name == String(repeating: family, count: 14))
    }

    @Test("At most 30 habits, names cut at 100 characters")
    func limits() {
        let habits = (0..<35).map { habit("H\($0)") }
        #expect(summaries(habits).count == 30)
        #expect(summaries(habits).first?.name == "H0")
        let long = summaries([habit(String(repeating: "a", count: 150))])
        #expect(long.first?.name.count == 100)
    }
}
