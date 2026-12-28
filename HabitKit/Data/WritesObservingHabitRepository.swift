//
//  WritesObservingHabitRepository.swift
//  HabitKit
//

import Foundation

/// Asıl repository'yi sarar; başarılı her yazmadan sonra `onWrite` çağrılır
/// (widget'ları yenileme ve hatırlatıcıları yeniden planlama).
// NEDEN decorator? ViewModel'ler ve use case'ler widget'tan ve bildirimlerden habersiz kalsın;
// uygulamanın hangi ekranından yazılırsa yazılsın ikisi de güncellensin.
@MainActor
final class WritesObservingHabitRepository: HabitRepository {
    private let base: HabitRepository
    private let onWrite: () -> Void

    /// `onWrite` dışarıdan veriliyor: uygulamada WidgetCenter ve hatırlatıcılar, testlerde sayaç.
    init(base: HabitRepository, onWrite: @escaping () -> Void) {
        self.base = base
        self.onWrite = onWrite
    }

    func fetchHabits() async throws -> [Habit] {
        try await base.fetchHabits()
    }

    func saveHabit(_ habit: Habit) async throws {
        try await base.saveHabit(habit)
        onWrite()
    }

    func deleteHabit(id: UUID) async throws {
        try await base.deleteHabit(id: id)
        onWrite()
    }

    func toggleCompletion(id: UUID, on date: Date) async throws {
        try await base.toggleCompletion(id: id, on: date)
        onWrite()
    }

    func setPauses(_ pauses: [PausePeriod], id: UUID) async throws {
        try await base.setPauses(pauses, id: id)
        onWrite()
    }
}
