//
//  Habit.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

nonisolated struct Habit: Identifiable, Hashable, Sendable {
    let id: UUID
    var name: String
    var details: String
    var icon: String
    var color: HabitColor
    let createdAt: Date
    /// Tamamlanan günler; saat diliminden bağımsız.
    var completedDays: Set<CalendarDay>
    var reminder: Reminder?
    var goal: HabitGoal
    /// Duraklatılan dönemler, eskiden yeniye. En fazla biri açık uçlu (hâlâ duraklatılmış).
    var pauses: [PausePeriod]
    /// Arşivlendiği gün; nil ise listede. Arşivdeki alışkanlık o günden itibaren beklenmez.
    var archivedOn: CalendarDay?

    init(id: UUID = UUID(), name: String, details: String = "", icon: String, color: HabitColor, createdAt: Date = .now,
         completedDays: Set<CalendarDay> = [], reminder: Reminder? = nil, goal: HabitGoal = .everyDay, pauses: [PausePeriod] = [],
         archivedOn: CalendarDay? = nil) {
        self.id = id
        self.name = name
        self.details = details
        self.icon = icon
        self.color = color
        self.createdAt = createdAt
        self.completedDays = completedDays
        self.reminder = reminder
        self.goal = goal
        self.pauses = pauses
        self.archivedOn = archivedOn
    }

    /// Yerel tarihlerle kolaylık: her tarih cihazın saat dilimindeki gününe çevrilir.
    init(id: UUID = UUID(), name: String, details: String = "", icon: String, color: HabitColor, createdAt: Date = .now,
         completions: Set<Date>, timeZone: TimeZone = .current, reminder: Reminder? = nil, goal: HabitGoal = .everyDay, pauses: [PausePeriod] = []) {
        self.init(id: id, name: name, details: details, icon: icon, color: color, createdAt: createdAt,
                  completedDays: Set(completions.map { CalendarDay($0, timeZone: timeZone) }), reminder: reminder,
                  goal: goal, pauses: pauses)
    }

    // `calendar` parametreleri saat dilimi ve hafta başı için okunuyor; gün hesabı hep miladi (CalendarDay).
    // Seri ve oran kuralları StreakCalculator'da; buradakiler sadece kısayol.

    func streaks(today: Date = .now, calendar: Calendar = .current) -> StreakCalculator {
        StreakCalculator(habit: self, today: today, calendar: calendar)
    }

    func isCompleted(on date: Date, calendar: Calendar = .current) -> Bool {
        completedDays.contains(CalendarDay(date, timeZone: calendar.timeZone))
    }

    func currentStreak(today: Date = .now, calendar: Calendar = .current) -> Int {
        streaks(today: today, calendar: calendar).current
    }

    func longestStreak(today: Date = .now, calendar: Calendar = .current) -> Int {
        streaks(today: today, calendar: calendar).longest
    }

    /// Takibin başladığı gün: createdAt ile bugüne kadarki ilk tamamlamanın erken olanı.
    func trackingStartDay(today: Date = .now, calendar: Calendar = .current) -> CalendarDay {
        streaks(today: today, calendar: calendar).start
    }

    func trackingStart(today: Date = .now, calendar: Calendar = .current) -> Date {
        trackingStartDay(today: today, calendar: calendar).date(timeZone: calendar.timeZone)
    }

    /// Takip başladığından bugüne yapılma oranı. 0...1 arası.
    func completionRate(today: Date = .now, calendar: Calendar = .current) -> Double {
        let streaks = streaks(today: today, calendar: calendar)
        return streaks.rate(from: streaks.start, through: streaks.today)
    }

    /// Verilen tarihin ayında, takip başladıktan bugüne kadar geçen günlerdeki oran.
    /// Takip başlamadan önceki ya da gelecekteki bir ay için 0.
    func completionRate(inMonthOf month: Date, today: Date = .now, calendar: Calendar = .current) -> Double {
        let monthDay = CalendarDay(month, timeZone: calendar.timeZone)
        let firstOfMonth = CalendarDay(year: monthDay.year, month: monthDay.month, day: 1)
        let firstOfNext = monthDay.month == 12
            ? CalendarDay(year: monthDay.year + 1, month: 1, day: 1)
            : CalendarDay(year: monthDay.year, month: monthDay.month + 1, day: 1)
        return streaks(today: today, calendar: calendar).rate(from: firstOfMonth, through: firstOfNext.adding(days: -1))
    }

    /// Özet, widget ve kilim toplamlarında o gün sayılır mı; kural StreakCalculator.isExpected'da.
    func isExpected(on date: Date, today: Date = .now, calendar: Calendar = .current) -> Bool {
        streaks(today: today, calendar: calendar).isExpected(on: CalendarDay(date, timeZone: calendar.timeZone))
    }

    mutating func toggleCompletion(on date: Date, calendar: Calendar = .current) {
        let day = CalendarDay(date, timeZone: calendar.timeZone)
        if completedDays.contains(day) {
            completedDays.remove(day)
        } else {
            completedDays.insert(day)
        }
    }

    // MARK: - Duraklatma

    func isPaused(on day: CalendarDay) -> Bool {
        effectivePauses.contains { $0.contains(day) }
    }

    /// Seri, oran, kilim ve hatırlatıcının saydığı duraklatmalar: kullanıcınınkiler ve arşiv.
    // NEDEN arşiv duraklatma gibi? Arşivlenen alışkanlık o günden sonra beklenmesin ama önceki
    // günler (bu haftanın kilimi dahil) hiç değişmesin. Duraklatma kuralları bunu zaten sağlıyor.
    var effectivePauses: [PausePeriod] {
        guard let archivedOn else { return pauses }
        return pauses + [PausePeriod(start: archivedOn, end: nil)]
    }

    var isArchived: Bool { archivedOn != nil }

    // MARK: - Arşiv

    mutating func archive(on day: CalendarDay) {
        guard archivedOn == nil else { return }
        archivedOn = day
    }

    /// Arşivden çıkarır; arşivde geçen günler duraklatma olarak kalır, geçmiş değişmez.
    mutating func restore(on day: CalendarDay) {
        guard let archived = archivedOn else { return }
        archivedOn = nil
        // Kullanıcının kendi açık duraklatması zaten o günleri kapsıyor.
        if openPause == nil && archived < day {
            pauses.append(PausePeriod(start: archived, end: day))
        }
    }

    func isPaused(on date: Date, calendar: Calendar = .current) -> Bool {
        isPaused(on: CalendarDay(date, timeZone: calendar.timeZone))
    }

    /// Hâlâ süren duraklatma.
    var openPause: PausePeriod? {
        pauses.first { $0.end == nil }
    }

    /// Verilen günden itibaren duraklatır; zaten duraklatılmışsa değişmez.
    mutating func pause(on day: CalendarDay) {
        guard openPause == nil else { return }
        pauses.append(PausePeriod(start: day, end: nil))
    }

    /// Verilen günden itibaren devam eder; o gün aktif sayılır.
    mutating func resume(on day: CalendarDay) {
        guard let index = pauses.firstIndex(where: { $0.end == nil }) else { return }
        if pauses[index].start >= day {
            // Aynı gün duraklatıp devam etmek boş bir dönem; kaydedilmez, geçmiş değişmez.
            pauses.remove(at: index)
        } else {
            pauses[index].end = day
        }
    }
}
