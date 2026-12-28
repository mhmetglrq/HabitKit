//
//  MarkHabitDoneUseCase.swift
//  HabitKit
//

import Foundation

/// Bildirimdeki "Mark done": günü sadece yapılmamışsa işaretler.
// NEDEN toggle değil? Aynı aksiyon iki kez gelirse (ya da gün widget'tan zaten işaretlendiyse)
// toggle işareti geri alırdı.
@MainActor
struct MarkHabitDoneUseCase {
    let repository: HabitRepository

    /// İşaretlendiyse true; zaten yapılmışsa ya da alışkanlık yoksa false.
    @discardableResult
    func markDone(id: UUID, on date: Date, calendar: Calendar = .current) async throws -> Bool {
        guard let habit = try await repository.fetchHabits().first(where: { $0.id == id }),
              !habit.isCompleted(on: date, calendar: calendar) else { return false }
        try await repository.toggleCompletion(id: id, on: date)
        return true
    }
}
