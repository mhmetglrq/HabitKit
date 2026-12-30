//
//  AddHabitUseCase.swift
//  HabitKit
//

import Foundation

enum HabitLimitError: Error, Equatable {
    case limitReached
}

// NEDEN ayrı bir use case? Alışkanlık hem formdan hem AI önerilerinden eklenebiliyor.
// Ücretsiz limit kuralı tek yerde durursa hiçbir giriş noktası onu atlayamaz.
@MainActor
struct AddHabitUseCase {
    static let freeHabitLimit = 3

    private let repository: HabitRepository
    private let entitlements: EntitlementService
    /// false ise (Pro kapalı) sınır yok.
    let hasHabitLimit: Bool

    init(repository: HabitRepository, entitlements: EntitlementService, proEnabled: Bool = true) {
        self.repository = repository
        self.entitlements = entitlements
        self.hasHabitLimit = proEnabled
    }

    func canAdd(currentCount: Int) -> Bool {
        !hasHabitLimit || entitlements.isPro || currentCount < Self.freeHabitLimit
    }

    func add(_ habit: Habit) async throws {
        // NEDEN sayıyı ekrandan değil repository'den alıyoruz? Ekrandaki liste eski olabilir
        // (ör. başka bir sheet'ten eklenmiş alışkanlık); kural gerçek veriye göre işlemeli.
        // Arşivdekiler limite sayılmaz.
        let count = try await repository.fetchHabits().filter { !$0.isArchived }.count
        guard canAdd(currentCount: count) else { throw HabitLimitError.limitReached }
        try await repository.saveHabit(habit)
    }
}
