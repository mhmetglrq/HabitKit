//
//  HabitListViewModelTests.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Habit List ViewModel")
struct HabitListViewModelTests {

    private func makeHabits(_ count: Int) -> [Habit] {
        (0..<count).map { Habit(name: "Habit \($0)", icon: "star.fill", color: .blue) }
    }

    private func makeLoadedViewModel(
        habits: [Habit],
        isPro: Bool = false
    ) async -> (HabitListViewModel, FakeHabitRepository) {
        let repository = FakeHabitRepository(habits: habits)
        let useCase = AddHabitUseCase(
            repository: repository,
            entitlements: FakeEntitlementService(isPro: isPro)
        )
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: useCase)
        await viewModel.load()
        return (viewModel, repository)
    }

    @Test("Toggle updates habits before repository finishes")
    func toggleIsOptimistic() async throws {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(1))
        let habit = try #require(viewModel.habits.first)
        repository.isGateClosed = true

        let task = Task { await viewModel.toggleToday(habit) }
        await repository.waitUntilBlocked()

        #expect(repository.isWaitingAtGate)
        #expect(viewModel.habits[0].isCompleted(on: .now))
        #expect(repository.storedHabits[0].isCompleted(on: .now) == false)

        repository.openGate()
        await task.value

        #expect(viewModel.habits[0].isCompleted(on: .now))
        #expect(repository.storedHabits[0].isCompleted(on: .now))
        #expect(viewModel.errorMessage == nil)
    }

    @Test("Failed toggle rolls back and sets error")
    func failedToggleRollsBack() async throws {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(1))
        let habit = try #require(viewModel.habits.first)
        repository.shouldFail = true

        await viewModel.toggleToday(habit)

        #expect(viewModel.habits[0].isCompleted(on: .now) == false)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Toggling a past day only changes that day")
    func togglePastDay() async throws {
        let (viewModel, _) = await makeLoadedViewModel(habits: makeHabits(1))
        let habit = try #require(viewModel.habits.first)
        let yesterday = try #require(Calendar.current.date(byAdding: .day, value: -1, to: .now))

        await viewModel.toggle(habit, on: yesterday)

        #expect(viewModel.habits[0].isCompleted(on: yesterday))
        #expect(viewModel.habits[0].isCompleted(on: .now) == false)
    }

    @Test("Delete removes habit")
    func deleteRemovesHabit() async throws {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(2))
        let habit = try #require(viewModel.habits.first)

        await viewModel.delete(habit)

        #expect(viewModel.habits.map(\.id) == [repository.storedHabits[0].id])
        #expect(repository.storedHabits.contains { $0.id == habit.id } == false)
    }

    @Test("Failed delete restores habit")
    func failedDeleteRestoresHabit() async throws {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(3))
        let originalOrder = viewModel.habits.map(\.id)
        let habit = viewModel.habits[1]
        repository.shouldFail = true

        await viewModel.delete(habit)

        #expect(viewModel.habits.map(\.id) == originalOrder)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Free plan cannot add more than three habits")
    func freePlanLimit() async {
        let (belowLimit, _) = await makeLoadedViewModel(habits: makeHabits(2))
        #expect(belowLimit.canAddHabit)

        let (atLimit, _) = await makeLoadedViewModel(habits: makeHabits(3))
        #expect(atLimit.canAddHabit == false)
    }

    @Test("Pro plan has no limit")
    func proPlanHasNoLimit() async {
        let (viewModel, _) = await makeLoadedViewModel(habits: makeHabits(5), isPro: true)

        #expect(viewModel.canAddHabit)
    }

    @Test("Reload keeps existing habits visible")
    func reloadKeepsHabitsVisible() async {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(2))
        repository.isGateClosed = true

        let task = Task { await viewModel.load() }
        await repository.waitUntilBlocked()

        #expect(viewModel.isLoading)
        #expect(viewModel.showsInitialLoading == false)
        #expect(viewModel.habits.count == 2)

        repository.openGate()
        await task.value
    }

    @Test("Failed reload keeps habits and shows non-blocking error")
    func failedReloadKeepsHabits() async {
        let (viewModel, repository) = await makeLoadedViewModel(habits: makeHabits(2))
        repository.shouldFail = true

        await viewModel.load()

        #expect(viewModel.habits.count == 2)
        #expect(viewModel.loadError == nil)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Failed first load shows full screen error")
    func failedFirstLoad() async {
        let repository = FakeHabitRepository(habits: makeHabits(1))
        repository.shouldFail = true
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())
        let viewModel = HabitListViewModel(repository: repository, addHabitUseCase: useCase)

        await viewModel.load()

        #expect(viewModel.hasLoaded == false)
        #expect(viewModel.loadError != nil)
    }
}

@MainActor
@Suite("Habit Detail ViewModel")
struct HabitDetailViewModelTests {

    private func makeViewModel(
        _ habit: Habit = Habit(name: "Read", icon: "book.fill", color: .orange)
    ) -> (HabitDetailViewModel, FakeHabitRepository) {
        let repository = FakeHabitRepository(habits: [habit])
        return (HabitDetailViewModel(habit: habit, repository: repository, permission: FakeNotificationPermission()), repository)
    }

    @Test("Tapping a past day marks it")
    func togglePastDay() async throws {
        let (viewModel, repository) = makeViewModel()
        let threeDaysAgo = try #require(Calendar.current.date(byAdding: .day, value: -3, to: .now))

        await viewModel.toggle(on: threeDaysAgo)

        #expect(viewModel.isCompleted(on: threeDaysAgo))
        #expect(repository.storedHabits[0].isCompleted(on: threeDaysAgo))
        #expect(viewModel.longestStreak == 1)
    }

    @Test("Future days cannot be marked")
    func futureDayIgnored() async throws {
        let (viewModel, repository) = makeViewModel()
        let tomorrow = try #require(Calendar.current.date(byAdding: .day, value: 1, to: .now))

        await viewModel.toggle(on: tomorrow)

        #expect(viewModel.isCompleted(on: tomorrow) == false)
        #expect(repository.storedHabits[0].completedDays.isEmpty)
    }

    @Test("Failed day toggle rolls back")
    func failedToggleRollsBack() async throws {
        let (viewModel, repository) = makeViewModel()
        repository.shouldFail = true

        await viewModel.toggle(on: .now)

        #expect(viewModel.isCompleted(on: .now) == false)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Delete marks the habit as deleted")
    func deleteHabit() async {
        let (viewModel, repository) = makeViewModel()

        await viewModel.delete()

        #expect(viewModel.isDeleted)
        #expect(repository.storedHabits.isEmpty)
    }

    @Test("Failed delete keeps the screen open")
    func failedDelete() async {
        let (viewModel, repository) = makeViewModel()
        repository.shouldFail = true

        await viewModel.delete()

        #expect(viewModel.isDeleted == false)
        #expect(viewModel.errorMessage != nil)
    }

    @Test("Refresh picks up changes and detects removal")
    func refresh() async throws {
        let habit = Habit(name: "Read", icon: "book.fill", color: .orange)
        let (viewModel, repository) = makeViewModel(habit)
        var edited = habit
        edited.name = "Read 20 pages"
        try await repository.saveHabit(edited)

        await viewModel.refresh()
        #expect(viewModel.habit.name == "Read 20 pages")

        try await repository.deleteHabit(id: habit.id)
        await viewModel.refresh()
        #expect(viewModel.isDeleted)
    }

    @Test("Calendar starts on the current month and cannot go into the future")
    func calendarStartsOnCurrentMonth() {
        let (viewModel, _) = makeViewModel()

        #expect(viewModel.isShowingCurrentMonth)
        #expect(viewModel.canShowNextMonth == false)
        viewModel.showNextMonth()
        #expect(viewModel.isShowingCurrentMonth)
    }

    @Test("Calendar goes back at least twelve months")
    func calendarGoesBackTwelveMonths() {
        // Bugün oluşturuldu; yine de 12 ay geriye gidilebilmeli, daha fazlası değil.
        let (viewModel, _) = makeViewModel()

        var steps = 0
        while viewModel.canShowPreviousMonth {
            viewModel.showPreviousMonth()
            steps += 1
        }

        #expect(steps == 12)
        #expect(viewModel.canShowNextMonth)
        viewModel.showNextMonth()
        #expect(viewModel.displayedMonth > viewModel.earliestMonth)
    }

    @Test("Calendar reaches the month of the earliest completion")
    func calendarReachesEarliestCompletion() throws {
        let old = try #require(Calendar.current.date(byAdding: .month, value: -20, to: .now))
        let (viewModel, _) = makeViewModel(Habit(name: "Read", icon: "book.fill", color: .orange, completions: [Calendar.current.startOfDay(for: old)]))

        var steps = 0
        while viewModel.canShowPreviousMonth {
            viewModel.showPreviousMonth()
            steps += 1
        }

        #expect(steps == 20)
    }

    @Test("Month days are padded to the first weekday")
    func monthDaysPadding() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.firstWeekday = 2 // Monday
        let habit = Habit(name: "Read", icon: "book.fill", color: .orange)
        let viewModel = HabitDetailViewModel(habit: habit, repository: FakeHabitRepository(habits: [habit]), permission: FakeNotificationPermission(), calendar: calendar)

        let days = viewModel.monthDays
        let first = try #require(days.compactMap { $0 }.first)
        let padding = days.prefix { $0 == nil }.count

        #expect(calendar.component(.day, from: first) == 1)
        #expect(padding == (calendar.component(.weekday, from: first) + 5) % 7)
        #expect(days.compactMap { $0 }.count == calendar.range(of: .day, in: .month, for: first)?.count)
        #expect(viewModel.weekdaySymbols.first == calendar.shortWeekdaySymbols[1])
    }
}
