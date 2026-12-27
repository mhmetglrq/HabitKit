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
