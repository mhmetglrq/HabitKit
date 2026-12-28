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

    /// Saklanan biten haftalar, yeniden eskiye.
    private(set) var pastKilims: [KilimWeek] = []
    /// Kullanıcının dokunuşuyla bir satır ya da hafta tamamlandığında; ekran kutlamayı oynatır.
    private(set) var celebration: KilimCelebration?
    /// Dokunuşla kare dokunduğunda artar; hafif haptik bunu izler.
    private(set) var weaveFeedback = 0

    private let repository: HabitRepository
    private let addHabitUseCase: AddHabitUseCase
    private let kilimArchive: KilimArchive?
    private let calendar: Calendar
    private let now: () -> Date

    init(repository: HabitRepository, addHabitUseCase: AddHabitUseCase, kilimArchive: KilimArchive? = nil,
         calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase
        self.kilimArchive = kilimArchive
        self.calendar = calendar
        self.now = now
        self.today = now()
    }

    private var todayDay: CalendarDay { CalendarDay(today, timeZone: calendar.timeZone) }

    /// Bu haftanın kilimi; alışkanlıklardan canlı hesaplanır, işaretlemeyle anında değişir.
    var currentKilim: KilimWeek {
        KilimWeaver.week(
            starting: KilimWeaver.weekStart(containing: todayDay, firstWeekday: calendar.firstWeekday),
            habits: habits, today: todayDay, firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone
        )
    }

    /// Bugün yapılan ve beklenen alışkanlık sayısı ("2 of 3 woven").
    var todayProgress: (done: Int, expected: Int) {
        let day = todayDay
        let done = habits.filter { $0.completedDays.contains(day) }.count
        let expected = habits.filter {
            StreakCalculator(habit: $0, today: day, firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone)
                .isExpected(on: day)
        }.count
        return (done, expected)
    }

    var firstWeekday: Int { calendar.firstWeekday }

    /// Kilim kartındaki cümle.
    var kilimMessage: String {
        let week = currentKilim
        let (done, expected) = todayProgress
        let weekday = today.formatted(.dateTime.weekday(.wide))
        if week.isComplete { return "This week's kilim is complete." }
        if expected == 0 { return "Nothing due today. This row fills in when the day ends." }
        if done >= expected { return "\(weekday)'s row is woven." }
        return "Finish \(expected - done) more to complete \(weekday)'s row."
    }

    var canAddHabit: Bool {
        addHabitUseCase.canAdd(currentCount: habits.count)
    }

    /// Yenileme sırasında liste zaten ekrandaysa spinner göstermiyoruz; sadece ilk açılışta.
    var showsInitialLoading: Bool {
        isLoading && !hasLoaded
    }

    func load() async {
        // NEDEN? scenePhase, gün değişimi ve ilk açılış aynı anda tetikleyebilir;
        // üst üste fetch yapıp birbirinin sonucunu ezmesinler.
        guard !isLoading else { return }
        isLoading = true
        defer { isLoading = false }

        today = now()

        do {
            habits = try await repository.fetchHabits()
            hasLoaded = true
            loadError = nil
            await refreshKilims()
        } catch {
            if hasLoaded {
                errorMessage = error.localizedDescription
            } else {
                loadError = error.localizedDescription
            }
        }
    }

    func toggleToday(_ habit: Habit) async {
        await toggle(habit, on: now())
    }

    func toggle(_ habit: Habit, on date: Date) async {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }) else { return }

        // Optimistic: kullanıcı dokunduğu anda sonucu görsün; uzak repository'de
        // gecikme olsa bile buton ve grid beklemeden güncellenir.
        let before = currentKilim
        habits[index].toggleCompletion(on: date, calendar: calendar)
        celebrateIfNeeded(before: before, after: currentKilim, day: CalendarDay(date, timeZone: calendar.timeZone))

        do {
            try await repository.toggleCompletion(id: habit.id, on: date)
        } catch {
            // Index yeniden aranıyor: await sırasında liste değişmiş (ör. silme) olabilir.
            // Eski kopyayı geri yazmak yerine sadece bu günü geri çeviriyoruz; böylece
            // bu arada başka bir güne yapılmış işaretleme ezilmez.
            if let i = habits.firstIndex(where: { $0.id == habit.id }) {
                habits[i].toggleCompletion(on: date, calendar: calendar)
            }
            celebration = nil
            errorMessage = error.localizedDescription
        }
    }

    // NEDEN sadece dokunuşta? Yükleme ya da widget'tan gelen değişiklik kutlama oynatmasın;
    // kutlama kullanıcının o anki hareketinin karşılığı.
    private func celebrateIfNeeded(before: KilimWeek, after: KilimWeek, day: CalendarDay) {
        guard let row = after.row(of: day),
              before.rows[row] < KilimPattern.columns,
              after.rows[row] == KilimPattern.columns else {
            if after.wovenCount > before.wovenCount { weaveFeedback += 1 }
            return
        }
        weaveFeedback += 1
        celebration = KilimCelebration(kind: after.isComplete ? .week : .row, row: row)
    }

    private func refreshKilims() async {
        guard let kilimArchive else { return }
        // Arşiv hatası listeyi engellemesin; bir sonraki yüklemede tekrar denenir.
        if let weeks = try? await kilimArchive.refresh(habits: habits, now: today) {
            pastKilims = weeks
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

