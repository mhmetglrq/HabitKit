//
//  HabitRepository.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation


@MainActor
protocol HabitRepository {
    /// Arşivdekiler dahil bütün alışkanlıklar, listedeki sırayla.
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

    /// Verilen sırayı yazar. Listede olmayanlar (arşivdekiler) yerinde kalır.
    func reorderHabits(_ ids: [UUID]) async throws

    /// Arşiv gününü ve duraklatmaları birlikte yazar. nil arşivden çıkarır; alışkanlık listenin sonuna geçer.
    func setArchived(_ day: CalendarDay?, pauses: [PausePeriod], id: UUID) async throws
}
