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
    
    /// Yeni alışkanlığı bütünüyle ekler. Var olanda sadece formda düzenlenen alanları
    /// (isim, açıklama, ikon, renk, hatırlatıcı, hedef) yazar; tamamlanan günlere ve
    /// duraklatmalara dokunmaz.
    func saveHabit(_ habit: Habit) async throws
    
    func deleteHabit(id: UUID) async throws
    
    func toggleCompletion(id: UUID, on date: Date) async throws

    /// Sadece duraklatma dönemlerini yazar.
    // NEDEN ayrı? saveHabit duraklatmaları yazmıyor; günler gibi onlar da kendi metoduyla yazılır.
    func setPauses(_ pauses: [PausePeriod], id: UUID) async throws
}
