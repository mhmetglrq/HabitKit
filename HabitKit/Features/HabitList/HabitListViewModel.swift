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
    /// Arşivdekiler dahil, listedeki sırayla. Kilim bunlardan hesaplanır.
    // NEDEN arşivdekiler de? Arşivlenen alışkanlığın arşivden önceki işaretleri bu haftanın
    // kilimini değiştirmesin; arşiv gününden sonrası zaten beklenmiyor (Habit.effectivePauses).
    private(set) var allHabits: [Habit] = []
    /// Today listesi: arşivde olmayanlar.
    var habits: [Habit] { allHabits.filter { !$0.isArchived } }
    var archivedHabits: [Habit] { allHabits.filter(\.isArchived) }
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
    /// Pro kapalıyken sınır ve "free plan" metinleri yok.
    var hasHabitLimit: Bool { addHabitUseCase.hasHabitLimit }
    private let kilimArchive: KilimArchive?
    private let onboarding: OnboardingStore?
    private let archiveUseCase: ArchiveHabitUseCase
    private let calendar: Calendar
    private let now: () -> Date

    /// İlk açılış ekranı gösterilsin mi; ilk yüklemeden sonra belli olur.
    var showsOnboarding = false

    init(repository: HabitRepository, addHabitUseCase: AddHabitUseCase, kilimArchive: KilimArchive? = nil,
         onboarding: OnboardingStore? = nil, calendar: Calendar = .current, now: @escaping () -> Date = { .now }) {
        self.onboarding = onboarding
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase
        self.kilimArchive = kilimArchive
        self.archiveUseCase = ArchiveHabitUseCase(repository: repository, addHabitUseCase: addHabitUseCase,
                                                  timeZone: calendar.timeZone)
        self.calendar = calendar
        self.now = now
        self.today = now()
    }

    private var todayDay: CalendarDay { CalendarDay(today, timeZone: calendar.timeZone) }

    /// Bu haftanın kilimi; alışkanlıklardan canlı hesaplanır, işaretlemeyle anında değişir.
    var currentKilim: KilimWeek {
        KilimWeaver.week(
            starting: KilimWeaver.weekStart(containing: todayDay, firstWeekday: calendar.firstWeekday),
            habits: allHabits, today: todayDay, firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone
        )
    }

    /// Bugün yapılan ve beklenen alışkanlık sayısı ("2 of 3 woven").
    var todayProgress: (done: Int, expected: Int) {
        KilimWeaver.progress(habits: habits, today: todayDay, firstWeekday: calendar.firstWeekday,
                             timeZone: calendar.timeZone)
    }

    var firstWeekday: Int { calendar.firstWeekday }

    /// Kilim kartındaki cümle.
    var kilimMessage: String {
        let (done, expected) = todayProgress
        return KilimWeaver.message(week: currentKilim, done: done, expected: expected, today: today)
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
            allHabits = try await repository.fetchHabits()
            hasLoaded = true
            loadError = nil
            await refreshKilims()
            checkOnboarding()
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
        guard let index = allHabits.firstIndex(where: { $0.id == habit.id }) else { return }

        // Optimistic: kullanıcı dokunduğu anda sonucu görsün; uzak repository'de
        // gecikme olsa bile buton ve grid beklemeden güncellenir.
        let before = currentKilim
        allHabits[index].toggleCompletion(on: date, calendar: calendar)
        celebrateIfNeeded(before: before, after: currentKilim, day: CalendarDay(date, timeZone: calendar.timeZone))

        do {
            try await repository.toggleCompletion(id: habit.id, on: date)
        } catch {
            // Index yeniden aranıyor: await sırasında liste değişmiş (ör. silme) olabilir.
            // Eski kopyayı geri yazmak yerine sadece bu günü geri çeviriyoruz; böylece
            // bu arada başka bir güne yapılmış işaretleme ezilmez.
            if let i = allHabits.firstIndex(where: { $0.id == habit.id }) {
                allHabits[i].toggleCompletion(on: date, calendar: calendar)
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

    // NEDEN veriye bakılıyor? Bu sürümden önce kullanan biri için işaret yok; alışkanlığı ya da
    // saklanmış kilimi varsa mevcut kullanıcıdır, ilk açılış hiç gösterilmez ve işaretlenir.
    private func checkOnboarding() {
        guard let onboarding, !onboarding.isCompleted else { return }
        if allHabits.isEmpty && pastKilims.isEmpty {
            showsOnboarding = true
        } else {
            onboarding.isCompleted = true
        }
    }

    private func refreshKilims() async {
        guard let kilimArchive else { return }
        // Arşiv hatası listeyi engellemesin; bir sonraki yüklemede tekrar denenir.
        if let weeks = try? await kilimArchive.refresh(habits: allHabits, now: today) {
            pastKilims = weeks
        }
    }

    /// Kalıcı silme (arşiv ekranından).
    func delete(_ habit: Habit) async {
        guard let index = allHabits.firstIndex(where: { $0.id == habit.id }) else { return }
        let removed = allHabits.remove(at: index)

        do {
            try await repository.deleteHabit(id: habit.id)
        } catch {
            // Tüm listeyi yedekle değiştirmek, beklerken yapılan başka değişiklikleri
            // silerdi; sadece silineni eski yerine geri koyuyoruz.
            allHabits.insert(removed, at: min(index, allHabits.count))
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Sıralama

    /// Sürüklenen kartı hedef kartın yerine taşır; sadece ekranda. Bırakınca `saveOrder` yazar.
    func move(_ id: UUID, to target: UUID) {
        guard id != target,
              let from = allHabits.firstIndex(where: { $0.id == id }),
              let to = allHabits.firstIndex(where: { $0.id == target }) else { return }
        let habit = allHabits.remove(at: from)
        allHabits.insert(habit, at: to)
    }

    /// Erişilebilirlik: bir yukarı (-1) ya da aşağı (+1).
    func move(_ habit: Habit, by offset: Int) async {
        let list = habits
        guard let index = list.firstIndex(where: { $0.id == habit.id }),
              list.indices.contains(index + offset) else { return }
        move(habit.id, to: list[index + offset].id)
        await saveOrder()
    }

    func saveOrder() async {
        do {
            try await repository.reorderHabits(habits.map(\.id))
        } catch {
            errorMessage = error.localizedDescription
            await load()
        }
    }

    // MARK: - Arşiv

    /// Limitteyse false döner; ekran paywall'u açar.
    @discardableResult
    func restore(_ habit: Habit) async -> Bool {
        guard let index = allHabits.firstIndex(where: { $0.id == habit.id }) else { return true }
        do {
            var restored = try await archiveUseCase.restore(allHabits[index], now: now())
            restored.archivedOn = nil
            // Repository gibi listenin sonuna.
            allHabits.remove(at: index)
            allHabits.append(restored)
            return true
        } catch HabitLimitError.limitReached {
            return false
        } catch {
            errorMessage = error.localizedDescription
            return true
        }
    }
}
