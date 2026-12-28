//
//  WidgetReloadingHabitRepository.swift
//  HabitKit
//

import Foundation

/// Asıl repository'yi sarar; başarılı her yazmadan sonra widget'ları yeniler.
// NEDEN decorator? ViewModel'ler ve use case'ler widget'tan habersiz kalsın; uygulamanın hangi
// ekranından yazılırsa yazılsın widget güncellensin.
@MainActor
final class WidgetReloadingHabitRepository: HabitRepository {
    private let base: HabitRepository
    private let reload: () -> Void

    /// `reload` dışarıdan veriliyor: uygulamada WidgetCenter, testlerde sayaç.
    init(base: HabitRepository, reload: @escaping () -> Void) {
        self.base = base
        self.reload = reload
    }

    func fetchHabits() async throws -> [Habit] {
        try await base.fetchHabits()
    }

    func saveHabit(_ habit: Habit) async throws {
        try await base.saveHabit(habit)
        reload()
    }

    func deleteHabit(id: UUID) async throws {
        try await base.deleteHabit(id: id)
        reload()
    }

    func toggleCompletion(id: UUID, on date: Date) async throws {
        try await base.toggleCompletion(id: id, on: date)
        reload()
    }
}
