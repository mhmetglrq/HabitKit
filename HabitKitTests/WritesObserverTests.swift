//
//  WritesObserverTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

@MainActor
@Suite("Writes Observer")
struct WritesObserverTests {
    final class Counter { var value = 0 }

    private func make(_ base: FakeHabitRepository) -> (WritesObservingHabitRepository, Counter) {
        let counter = Counter()
        return (WritesObservingHabitRepository(base: base, onWrite: { counter.value += 1 }), counter)
    }

    @Test("Successful writes reload widgets")
    func writesReload() async throws {
        let habit = Habit(name: "Run", icon: "figure.run", color: .green)
        let (repository, reloads) = make(FakeHabitRepository())

        try await repository.saveHabit(habit)
        try await repository.toggleCompletion(id: habit.id, on: .now)
        try await repository.deleteHabit(id: habit.id)

        #expect(reloads.value == 3)
    }

    @Test("Reads do not reload widgets")
    func readsDoNotReload() async throws {
        let (repository, reloads) = make(FakeHabitRepository(habits: [Habit(name: "Run", icon: "figure.run", color: .green)]))

        _ = try await repository.fetchHabits()

        #expect(reloads.value == 0)
    }

    @Test("Failed writes do not reload widgets")
    func failuresDoNotReload() async {
        let habit = Habit(name: "Run", icon: "figure.run", color: .green)
        let base = FakeHabitRepository(habits: [habit])
        base.shouldFail = true
        let (repository, reloads) = make(base)

        _ = try? await repository.saveHabit(habit)
        _ = try? await repository.toggleCompletion(id: habit.id, on: .now)
        _ = try? await repository.deleteHabit(id: habit.id)

        #expect(reloads.value == 0)
    }
}
