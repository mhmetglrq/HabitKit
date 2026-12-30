//
//  FakeHabitRepository.swift
//  HabitKitTests
//

import Foundation
@testable import HabitKit

struct FakeError: LocalizedError {
    var errorDescription: String? { "Something went wrong" }
}

@MainActor
final class FakeHabitRepository: HabitRepository {
    private(set) var storedHabits: [Habit]
    var shouldFail = false

    // NEDEN kapı? Optimistic güncellemeyi test etmek için repository'nin "henüz dönmediği"
    // anı yakalamamız gerekiyor. Kapı kapalıyken bütün çağrılar test açana kadar bekler.
    var isGateClosed = false
    private(set) var isWaitingAtGate = false
    // Birden fazla çağrı aynı anda bekleyebilir (hızlı arka arkaya dokunuş).
    private var gateContinuations: [CheckedContinuation<Void, Never>] = []

    init(habits: [Habit] = []) {
        self.storedHabits = habits
    }

    func openGate() {
        isGateClosed = false
        let waiting = gateContinuations
        gateContinuations = []
        waiting.forEach { $0.resume() }
    }

    /// Bir çağrı kapıya ulaşana kadar bekler.
    func waitUntilBlocked() async {
        for _ in 0..<1_000 where !isWaitingAtGate {
            await Task.yield()
        }
    }

    func fetchHabits() async throws -> [Habit] {
        try await passGate()
        return storedHabits
    }

    func saveHabit(_ habit: Habit) async throws {
        try await passGate()
        if let index = storedHabits.firstIndex(where: { $0.id == habit.id }) {
            // Gerçek repository gibi: günler ve duraklatmalar korunur.
            var updated = habit
            updated.completedDays = storedHabits[index].completedDays
            updated.pauses = storedHabits[index].pauses
            updated.archivedOn = storedHabits[index].archivedOn
            storedHabits[index] = updated
        } else {
            storedHabits.append(habit)
        }
    }

    func deleteHabit(id: UUID) async throws {
        try await passGate()
        storedHabits.removeAll { $0.id == id }
    }

    func toggleCompletion(id: UUID, on date: Date) async throws {
        try await passGate()
        guard let index = storedHabits.firstIndex(where: { $0.id == id }) else { return }
        storedHabits[index].toggleCompletion(on: date)
    }

    func setPauses(_ pauses: [PausePeriod], id: UUID) async throws {
        try await passGate()
        guard let index = storedHabits.firstIndex(where: { $0.id == id }) else { return }
        storedHabits[index].pauses = pauses
    }

    func reorderHabits(_ ids: [UUID]) async throws {
        try await passGate()
        let listed = ids.compactMap { id in storedHabits.first { $0.id == id } }
        let rest = storedHabits.filter { !ids.contains($0.id) }
        storedHabits = listed + rest
    }

    func setArchived(_ day: CalendarDay?, pauses: [PausePeriod], id: UUID) async throws {
        try await passGate()
        guard let index = storedHabits.firstIndex(where: { $0.id == id }) else { return }
        var habit = storedHabits.remove(at: index)
        let wasArchived = habit.isArchived
        habit.archivedOn = day
        habit.pauses = pauses
        // Gerçek repository gibi: arşivden çıkan sona geçer.
        if wasArchived && day == nil { storedHabits.append(habit) } else { storedHabits.insert(habit, at: index) }
    }

    private func passGate() async throws {
        if isGateClosed {
            isWaitingAtGate = true
            await withCheckedContinuation { gateContinuations.append($0) }
            isWaitingAtGate = false
        }
        if shouldFail { throw FakeError() }
    }
}
