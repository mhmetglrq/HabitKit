//
//  HabitRepository.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation


@MainActor
protocol HabitRepository {
    func fetchHabits() async throws -> [Habit]
    
    func saveHabit(_ habit: Habit) async throws
    
    func deleteHabit(id: UUID) async throws
    
    func toggleCompletion(id: UUID, on date: Date) async throws

    /// Sadece duraklatma dönemlerini yazar.
    // NEDEN ayrı? saveHabit bütün alışkanlığı yazar; detay ekranı açıkken widget'tan işaretlenen
    // bir gün, ekrandaki eski kopyayla ezilmesin.
    func setPauses(_ pauses: [PausePeriod], id: UUID) async throws
}
