//
//  OnboardingTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Onboarding")
struct OnboardingTests {

    private func listViewModel(habits: [Habit], kilims: [KilimWeek] = [], store: OnboardingStore) async -> HabitListViewModel {
        let repository = FakeHabitRepository(habits: habits)
        let viewModel = HabitListViewModel(
            repository: repository,
            addHabitUseCase: AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService()),
            kilimArchive: KilimArchive(repository: FakeKilimRepository(weeks: kilims)),
            onboarding: store
        )
        await viewModel.load()
        return viewModel
    }

    @Test("A new user with no data sees it once")
    func newUser() async {
        let store = InMemoryOnboardingStore(isCompleted: false)
        #expect(await listViewModel(habits: [], store: store).showsOnboarding)
        store.isCompleted = true
        #expect(await listViewModel(habits: [], store: store).showsOnboarding == false)
    }

    @Test("Existing users never see it, even if they later have no habits", arguments: [true, false])
    func existingUser(hasHabit: Bool) async {
        let store = InMemoryOnboardingStore(isCompleted: false)
        let habits = hasHabit ? [Habit(name: "Run", icon: "star", color: .green)] : []
        let kilims = hasHabit ? [] : [KilimWeek(weekStart: CalendarDay(year: 2026, month: 12, day: 14), patternID: "eye", rows: [9, 0, 0, 0, 0, 0, 0])]
        #expect(await listViewModel(habits: habits, kilims: kilims, store: store).showsOnboarding == false)
        #expect(store.isCompleted)
        #expect(await listViewModel(habits: [], store: store).showsOnboarding == false)
    }

    @Test("Picked presets are added in order; skipping adds nothing")
    func finishAndSkip() async {
        let repository = FakeHabitRepository()
        let store = InMemoryOnboardingStore(isCompleted: false)
        let viewModel = OnboardingViewModel(store: store, addHabitUseCase: AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService()))
        viewModel.toggle(HabitPreset.all[3])
        viewModel.toggle(HabitPreset.all[0])
        #expect(await viewModel.finish())
        #expect(repository.storedHabits.map(\.name) == ["Stretch", "Walk"])
        #expect(store.isCompleted)

        let skipStore = InMemoryOnboardingStore(isCompleted: false)
        let skipping = OnboardingViewModel(store: skipStore, addHabitUseCase: AddHabitUseCase(repository: FakeHabitRepository(), entitlements: FakeEntitlementService()))
        skipping.skip()
        #expect(skipStore.isCompleted)
    }

    @Test("Free plan picks at most the free limit; Pro picks any", arguments: [false, true])
    func selectionLimit(isPro: Bool) {
        let viewModel = OnboardingViewModel(store: InMemoryOnboardingStore(isCompleted: false),
                                            addHabitUseCase: AddHabitUseCase(repository: FakeHabitRepository(), entitlements: FakeEntitlementService(isPro: isPro)))
        HabitPreset.all.forEach(viewModel.toggle)
        #expect(viewModel.selected.count == (isPro ? HabitPreset.all.count : AddHabitUseCase.freeHabitLimit))
        #expect(viewModel.canSelect(HabitPreset.all[5]) == isPro)
    }
}
