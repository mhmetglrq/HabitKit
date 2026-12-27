//
//  HabitListViewModel.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitListViewModel {
    private(set) var habits: [Habit] = []
    private(set) var isLoading = false
    private(set) var hasLoaded = false
    // Grid ve kartlar bu değeri okur; yenilemede güncellenince gün değişimi ekrana yansır.
    private(set) var today: Date = .now

    /// İlk yükleme başarısız olduysa; ekranda gösterilecek veri yok, tam ekran hata.
    private(set) var loadError: String?
    /// Veri ekrandayken oluşan hatalar; liste yerinde kalır, alert olarak gösterilir.
    var errorMessage: String?

    private let repository: HabitRepository
    private let addHabitUseCase: AddHabitUseCase

    init(repository: HabitRepository, addHabitUseCase: AddHabitUseCase) {
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase
    }

    var canAddHabit: Bool {
        addHabitUseCase.canAdd(currentCount: habits.count)
    }

    /// Yenileme sırasında liste zaten ekrandaysa spinner göstermiyoruz; sadece ilk açılışta.
    var showsInitialLoading: Bool {
        isLoading && !hasLoaded
    }

    var todayProgress: Double {
        lifeIntensity(on: today)
    }

    func lifeIntensity(on date: Date) -> Double {
        guard !habits.isEmpty else { return 0 }
        let done = habits.filter { $0.isCompleted(on: date) }.count
        return Double(done) / Double(habits.count)
    }

    func load() async {
        // NEDEN? scenePhase, gün değişimi ve ilk açılış aynı anda tetikleyebilir;
        // üst üste fetch yapıp birbirinin sonucunu ezmesinler.
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        today = .now

        do {
            habits = try await repository.fetchHabits()
            hasLoaded = true
            loadError = nil
        } catch {
            if hasLoaded {
                errorMessage = error.localizedDescription
            } else {
                loadError = error.localizedDescription
            }
        }
    }

    func toggleToday(_ habit: Habit) async {
        await toggle(habit, on: .now)
    }

    func toggle(_ habit: Habit, on date: Date) async {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }

        // Optimistic: kullanıcı dokunduğu anda sonucu görsün; uzak repository'de
        // gecikme olsa bile buton ve grid beklemeden güncellenir.
        habits[index].toggleCompletion(on: date)

        do {
            try await repository.toggleCompletion(id: habit.id, on: date)
        } catch {
            // Index yeniden aranıyor: await sırasında liste değişmiş (ör. silme) olabilir.
            // Eski kopyayı geri yazmak yerine sadece bu günü geri çeviriyoruz; böylece
            // bu arada başka bir güne yapılmış işaretleme ezilmez.
            if let i = habits.firstIndex(where: { $0.id == habit.id }) {
                habits[i].toggleCompletion(on: date)
            }
            errorMessage = error.localizedDescription
        }
    }

    func delete(_ habit: Habit) async {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }
        let removed = habits.remove(at: index)

        do {
            try await repository.deleteHabit(id: habit.id)
        } catch {
            // Tüm listeyi yedekle değiştirmek, beklerken yapılan başka değişiklikleri
            // silerdi; sadece silineni eski yerine geri koyuyoruz.
            habits.insert(removed, at: min(index, habits.count))
            errorMessage = error.localizedDescription
        }
    }
}
