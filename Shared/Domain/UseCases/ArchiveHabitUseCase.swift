//
//  ArchiveHabitUseCase.swift
//  HabitKit
//

import Foundation

/// Arşivleme ve arşivden geri alma.
// NEDEN geri almada limit? Arşivdekiler ücretsiz limite sayılmıyor; geri alma da ekleme gibi
// limiti kontrol etmezse arşivleyip yenisini ekleyerek limit aşılabilirdi.
@MainActor
struct ArchiveHabitUseCase {
    private let repository: HabitRepository
    private let addHabitUseCase: AddHabitUseCase
    private let timeZone: TimeZone

    init(repository: HabitRepository, addHabitUseCase: AddHabitUseCase, timeZone: TimeZone = .current) {
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase
        self.timeZone = timeZone
    }

    /// Arşivlenmiş hali.
    @discardableResult
    func archive(_ habit: Habit, now: Date = .now) async throws -> Habit {
        var archived = habit
        archived.archive(on: CalendarDay(now, timeZone: timeZone))
        try await repository.setArchived(archived.archivedOn, pauses: archived.pauses, id: habit.id)
        return archived
    }

    /// Geri alınmış hali. Limitteyse `HabitLimitError.limitReached`.
    @discardableResult
    func restore(_ habit: Habit, now: Date = .now) async throws -> Habit {
        let active = try await repository.fetchHabits().filter { !$0.isArchived }.count
        guard addHabitUseCase.canAdd(currentCount: active) else { throw HabitLimitError.limitReached }
        var restored = habit
        restored.restore(on: CalendarDay(now, timeZone: timeZone))
        try await repository.setArchived(nil, pauses: restored.pauses, id: habit.id)
        return restored
    }
}
