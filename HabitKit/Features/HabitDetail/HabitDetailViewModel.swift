//
//  HabitDetailViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitDetailViewModel {
    private(set) var habit: Habit
    private(set) var today: Date = .now
    /// Alışkanlık silindiğinde ya da arşivlendiğinde (burada ya da başka yerde) ekran kendini kapatır.
    private(set) var isDeleted = false
    private(set) var isArchiving = false
    private(set) var isDeleting = false
    /// Takvimde görüntülenen ayın ilk günü.
    private(set) var displayedMonth: Date
    /// Bildirim izni Ayarlar'dan kapatılmış; hatırlatıcı kurulu olsa da gelmez.
    private(set) var notificationsDenied = false
    var errorMessage: String?

    private let repository: HabitRepository
    private let permission: NotificationPermission
    private let calendar: Calendar
    private var isRefreshing = false

    init(habit: Habit, repository: HabitRepository, permission: NotificationPermission, calendar: Calendar = .current) {
        self.habit = habit
        self.repository = repository
        self.permission = permission
        self.calendar = calendar
        self.displayedMonth = calendar.dateInterval(of: .month, for: .now)?.start ?? .now
    }

    var currentStreak: Int { habit.currentStreak(today: today, calendar: calendar) }

    /// Dev sayının yanındaki birim.
    var streakUnit: String { habit.goal.isWeekly ? "week streak" : "day streak" }

    /// Haftalık hedefte "2 of 3 this week"; her gün hedefinde nil.
    var weekProgress: String? {
        guard habit.goal.isWeekly else { return nil }
        let week = habit.streaks(today: today, calendar: calendar).thisWeek
        return "\(week.done) of \(week.target) this week"
    }

    // MARK: - Duraklatma

    private(set) var isChangingPause = false

    /// Bugün duraklatılmış mı.
    var isPaused: Bool { habit.isPaused(on: today, calendar: calendar) }

    /// Süren duraklatmanın başladığı gün.
    var pausedSince: Date? {
        guard isPaused, let pause = habit.openPause else { return nil }
        return pause.start.date(timeZone: calendar.timeZone)
    }

    func isPaused(on date: Date) -> Bool { habit.isPaused(on: date, calendar: calendar) }

    /// Bugünden itibaren duraklatır.
    func pause() async {
        await changePauses { $0.pause(on: CalendarDay(.now, timeZone: calendar.timeZone)) }
    }

    /// Bugünden itibaren devam eder; bugün aktif sayılır.
    func resume() async {
        await changePauses { $0.resume(on: CalendarDay(.now, timeZone: calendar.timeZone)) }
    }

    private func changePauses(_ change: (inout Habit) -> Void) async {
        guard !isChangingPause else { return }
        isChangingPause = true
        defer { isChangingPause = false }

        let previous = habit.pauses
        today = .now
        change(&habit)
        do {
            try await repository.setPauses(habit.pauses, id: habit.id)
        } catch {
            habit.pauses = previous
            errorMessage = error.localizedDescription
        }
    }

    /// "9:00 AM · Every day"; hatırlatıcı yoksa nil.
    var reminderSummary: String? {
        guard let reminder = habit.reminder,
              let time = calendar.date(bySettingHour: reminder.hour, minute: reminder.minute, second: 0, of: today) else { return nil }
        var style = Date.FormatStyle(date: .omitted, time: .shortened)
        style.timeZone = calendar.timeZone
        return "\(time.formatted(style)) · \(reminder.daysSummary(calendar: calendar))"
    }
    /// Hatırlatıcı var ama izin olmadığı için gelmeyecek.
    var showsRemindersOff: Bool { habit.reminder != nil && notificationsDenied }

    /// Ekran açılınca ve uygulama öne gelince: izin Ayarlar'dan değişmiş olabilir.
    func refreshNotificationStatus() async {
        notificationsDenied = await permission.status() == .denied
    }

    var longestStreak: Int { habit.longestStreak(calendar: calendar) }
    var monthRate: Double { habit.completionRate(inMonthOf: displayedMonth, today: today, calendar: calendar) }

    // MARK: - Takvim

    var isShowingCurrentMonth: Bool {
        calendar.isDate(displayedMonth, equalTo: today, toGranularity: .month)
    }

    // NEDEN en az 12 ay? Alttaki 12 aylık grid'de görülen her güne takvimden de ulaşılabilsin;
    // takip daha eskiye gidiyorsa (ör. geçmiş günler işaretlenmişse) o aya kadar.
    var earliestMonth: Date {
        let trackingMonth = startOfMonth(habit.trackingStart(today: today, calendar: calendar))
        let yearAgo = calendar.date(byAdding: .month, value: -12, to: startOfMonth(today))!
        return min(trackingMonth, yearAgo)
    }

    var canShowPreviousMonth: Bool { displayedMonth > earliestMonth }
    var canShowNextMonth: Bool { !isShowingCurrentMonth && displayedMonth < startOfMonth(today) }

    func showPreviousMonth() {
        guard canShowPreviousMonth else { return }
        displayedMonth = calendar.date(byAdding: .month, value: -1, to: displayedMonth)!
    }

    func showNextMonth() {
        guard canShowNextMonth else { return }
        displayedMonth = calendar.date(byAdding: .month, value: 1, to: displayedMonth)!
    }

    /// Görüntülenen ayın günleri; başta haftanın ilk gününe hizalamak için nil'ler var.
    var monthDays: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: displayedMonth) else { return [] }
        let weekday = calendar.component(.weekday, from: displayedMonth)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days = range.map { calendar.date(byAdding: .day, value: $0 - 1, to: displayedMonth) }
        return Array(repeating: nil, count: leading) + days
    }

    /// Takvim başlığındaki kısa gün adları, yerel ayarın hafta başlangıcına göre.
    var weekdaySymbols: [String] {
        let symbols = calendar.shortWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    func isFuture(_ date: Date) -> Bool {
        calendar.startOfDay(for: date) > calendar.startOfDay(for: today)
    }

    func isToday(_ date: Date) -> Bool {
        calendar.isDate(date, inSameDayAs: today)
    }

    private func startOfMonth(_ date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    // MARK: - Eylemler

    func isCompleted(on date: Date) -> Bool {
        habit.isCompleted(on: date, calendar: calendar)
    }

    func toggle(on date: Date) async {
        // Gelecek günü işaretlemek anlamsız; grid zaten göstermiyor ama kural burada da dursun.
        guard calendar.startOfDay(for: date) <= calendar.startOfDay(for: .now) else { return }

        // Optimistic: hücre dokunur dokunmaz boyansın, hata olursa sadece bu gün geri alınsın.
        habit.toggleCompletion(on: date, calendar: calendar)
        do {
            try await repository.toggleCompletion(id: habit.id, on: date)
        } catch {
            habit.toggleCompletion(on: date, calendar: calendar)
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        guard !isRefreshing, !isDeleted else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        today = .now
        do {
            // NEDEN tüm liste? Repository'de tekil fetch yok; MVP'de birkaç alışkanlık için
            // ayrı bir metot eklemek gereksiz.
            if let fresh = try await repository.fetchHabits().first(where: { $0.id == habit.id }), !fresh.isArchived {
                habit = fresh
            } else {
                isDeleted = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Today, widget'lar ve hatırlatıcılardan çıkarır; geçmiş kalır. Arşiv ekranından geri alınır.
    func archive() async {
        guard !isArchiving else { return }
        isArchiving = true
        defer { isArchiving = false }

        var archived = habit
        archived.archive(on: CalendarDay(.now, timeZone: calendar.timeZone))
        do {
            try await repository.setArchived(archived.archivedOn, pauses: archived.pauses, id: habit.id)
            isDeleted = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await repository.deleteHabit(id: habit.id)
            isDeleted = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
