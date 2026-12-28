//
//  GoalStreakTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

// Bütün testler İstanbul saatinde, hafta pazartesi başlar (TR).
private let istanbul = TimeZone(identifier: "Europe/Istanbul")!

private var turkishCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = istanbul
    calendar.firstWeekday = 2
    return calendar
}

private func day(_ year: Int, _ month: Int, _ day: Int) -> CalendarDay {
    CalendarDay(year: year, month: month, day: day)
}

/// Günün öğlesi: saat diliminde günün tam ortası, kenar durumlarından uzak.
private func noon(_ day: CalendarDay) -> Date {
    day.date(timeZone: istanbul).addingTimeInterval(12 * 60 * 60)
}

private func makeHabit(
    created: CalendarDay, done: [CalendarDay], goal: HabitGoal = .everyDay, pauses: [PausePeriod] = [], name: String = "Run"
) -> Habit {
    Habit(name: name, icon: "star", color: .green, createdAt: noon(created), completedDays: Set(done), goal: goal, pauses: pauses)
}

// MARK: - Plandaki seri tablosu

/// Tablonun bir satırı: en eskiden bugüne. ✓ yapıldı, ✗ kaçırıldı, · bugün henüz yapılmadı, ‖ duraklatıldı.
struct StreakRow: CustomTestStringConvertible, Sendable {
    let pattern: String
    let old: Int
    let new: Int

    var testDescription: String { "\(pattern.map(String.init).joined(separator: " ")) → old \(old), new \(new)" }

    static let today = CalendarDay(year: 2026, month: 12, day: 28)

    /// Desenden alışkanlık: ilk sembolün günü oluşturulma günü, son sembol bugün.
    var habit: Habit {
        let symbols = Array(pattern)
        let first = Self.today.adding(days: -(symbols.count - 1))
        var done: [CalendarDay] = []
        var pauses: [PausePeriod] = []
        var pauseStart: CalendarDay?
        for (offset, symbol) in symbols.enumerated() {
            let current = first.adding(days: offset)
            if symbol == "‖" {
                if pauseStart == nil { pauseStart = current }
            } else if let start = pauseStart {
                pauses.append(PausePeriod(start: start, end: current))
                pauseStart = nil
            }
            if symbol == "✓" { done.append(current) }
        }
        if let start = pauseStart { pauses.append(PausePeriod(start: start, end: nil)) }
        return makeHabit(created: first, done: done, pauses: pauses)
    }

    /// C4 öncesi kural: bugünden (yapılmadıysa dünden) geriye kesintisiz yapılan günler; duraklatma yoktu.
    var legacyStreak: Int {
        let done = habit.completedDays
        var current = Self.today
        if !done.contains(current) { current = current.adding(days: -1) }
        var streak = 0
        while done.contains(current) {
            streak += 1
            current = current.adding(days: -1)
        }
        return streak
    }
}

@Suite("Streak Table")
struct StreakTableTests {
    static let rows: [StreakRow] = [
        StreakRow(pattern: "✓✓✓✓✓", old: 5, new: 5),
        StreakRow(pattern: "✓✓✓✗✓✓", old: 2, new: 5),
        StreakRow(pattern: "✓✓✓✗✗✓✓", old: 2, new: 2),
        StreakRow(pattern: "✓✓✓✓✗·", old: 0, new: 4),
        StreakRow(pattern: "✓✓✗✓✗✓", old: 1, new: 4),
        StreakRow(pattern: "✓✓‖‖‖✓", old: 1, new: 3),
        StreakRow(pattern: "✓✗‖‖✗✓", old: 1, new: 1),
    ]

    @Test("Daily streak table from the plan", arguments: rows)
    func dailyRow(_ row: StreakRow) {
        let streaks = StreakCalculator(habit: row.habit, today: StreakRow.today, firstWeekday: 2, timeZone: istanbul)
        #expect(row.legacyStreak == row.old)
        #expect(streaks.current == row.new)
        // En uzun seri hiçbir zaman şimdikinden kısa olamaz.
        #expect(streaks.longest >= streaks.current)
    }

    @Test("Existing every-day habits never get a shorter streak", arguments: rows.filter { !$0.pattern.contains("‖") })
    func neverShorter(_ row: StreakRow) {
        #expect(row.new >= row.old)
    }

    @Test("Longest streak follows the same tolerance")
    func longest() {
        // ✓✓✗✓✓ ✗✗ ✓: ilk dört yapılan tek kaçırmayla birleşir (4), iki kaçırma bitirir.
        let row = StreakRow(pattern: "✓✓✗✓✓✗✗✓", old: 1, new: 1)
        let streaks = StreakCalculator(habit: row.habit, today: StreakRow.today, firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.longest == 4)
        #expect(streaks.current == 1)
    }
}

// MARK: - Haftalık

/// Haftalık örnekler: bugün çarşamba 30 Aralık; hafta pazartesi başlar.
struct WeeklyRow: CustomTestStringConvertible, Sendable {
    let previousWeeks: [Int]
    let thisWeek: Int
    let expected: Int

    var testDescription: String {
        "goal 3, previous weeks \(previousWeeks.map(String.init).joined(separator: ", ")), this week \(thisWeek) → \(expected)"
    }

    static let today = CalendarDay(year: 2026, month: 12, day: 30)
    static let thisMonday = CalendarDay(year: 2026, month: 12, day: 28)

    var habit: Habit {
        let firstMonday = Self.thisMonday.adding(days: -7 * previousWeeks.count)
        var done: [CalendarDay] = []
        for (week, count) in previousWeeks.enumerated() {
            done += (0..<count).map { firstMonday.adding(days: week * 7 + $0) }
        }
        done += (0..<thisWeek).map { Self.thisMonday.adding(days: $0) }
        return makeHabit(created: firstMonday, done: done, goal: .timesPerWeek(3))
    }
}

@Suite("Weekly Goal")
struct WeeklyGoalTests {
    static let rows: [WeeklyRow] = [
        WeeklyRow(previousWeeks: [3, 4, 2], thisWeek: 1, expected: 0),
        WeeklyRow(previousWeeks: [3, 3], thisWeek: 0, expected: 2),
        WeeklyRow(previousWeeks: [3, 3], thisWeek: 3, expected: 3),
    ]

    @Test("Weekly streak table from the plan", arguments: rows)
    func weeklyRow(_ row: WeeklyRow) {
        let streaks = StreakCalculator(habit: row.habit, today: WeeklyRow.today, firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.unit == .week)
        #expect(streaks.current == row.expected)
    }

    @Test("First week target is capped by the days left: created on Thursday")
    func createdThursday() {
        // 10 Aralık perşembe: perşembe–pazar 4 aktif gün, hedef 3.
        let habit = makeHabit(created: day(2026, 12, 10), done: [day(2026, 12, 10), day(2026, 12, 11), day(2026, 12, 12)],
                              goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 13), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.thisWeek.target == 3)
        #expect(streaks.thisWeek.done == 3)
        #expect(streaks.current == 1)
    }

    @Test("First week target is capped by the days left: created on Sunday")
    func createdSunday() {
        let habit = makeHabit(created: day(2026, 12, 13), done: [day(2026, 12, 13)], goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 13), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.thisWeek.target == 1)
        #expect(streaks.current == 1)

        // Ertesi hafta yeni hedef 3; sadece pazartesi yapıldı: içinde olunan hafta nötr.
        var next = habit
        next.completedDays.insert(day(2026, 12, 14))
        let monday = StreakCalculator(habit: next, today: day(2026, 12, 14), firstWeekday: 2, timeZone: istanbul)
        #expect(monday.thisWeek.target == 3)
        #expect(monday.current == 1)
    }

    @Test("A fully paused week is skipped, a partly paused week has a smaller target")
    func pausedWeeks() {
        // 14–20 Aralık tamamen duraklatıldı; 21–27 haftasının cuma–pazarı duraklatıldı (hedef min(3, 4) = 3).
        let habit = makeHabit(
            created: day(2026, 12, 7),
            done: [day(2026, 12, 7), day(2026, 12, 8), day(2026, 12, 9), day(2026, 12, 21), day(2026, 12, 22), day(2026, 12, 23)],
            goal: .timesPerWeek(3),
            pauses: [PausePeriod(start: day(2026, 12, 14), end: day(2026, 12, 21)),
                     PausePeriod(start: day(2026, 12, 25), end: day(2026, 12, 28))]
        )
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.current == 2)
        #expect(streaks.longest == 2)
    }

    @Test("Changing the goal recalculates current and longest streak")
    func goalChange() {
        // Son üç hafta: haftada 2'şer gün (pzt, sal). Her gün hedefinde iki kaçırma her haftayı bölüyor.
        var done: [CalendarDay] = []
        for week in 0..<3 {
            let monday = day(2026, 12, 7).adding(days: week * 7)
            done += [monday, monday.adding(days: 1)]
        }
        var habit = makeHabit(created: day(2026, 12, 7), done: done)
        let today = day(2026, 12, 27)
        let daily = StreakCalculator(habit: habit, today: today, firstWeekday: 2, timeZone: istanbul)
        #expect(daily.current == 0)
        #expect(daily.longest == 2)

        habit.goal = .timesPerWeek(2)
        let weekly = StreakCalculator(habit: habit, today: today, firstWeekday: 2, timeZone: istanbul)
        #expect(weekly.current == 3)
        #expect(weekly.longest == 3)

        habit.goal = .timesPerWeek(3)
        let harder = StreakCalculator(habit: habit, today: today, firstWeekday: 2, timeZone: istanbul)
        #expect(harder.current == 0)
        #expect(harder.longest == 0)
    }

    @Test("Stored weekly target maps to the goal; out of range means every day")
    func storedTarget() {
        #expect(HabitGoal(weeklyTarget: 7) == .everyDay)
        #expect(HabitGoal(weeklyTarget: 3) == .timesPerWeek(3))
        #expect(HabitGoal(weeklyTarget: 0) == .everyDay)
        #expect(HabitGoal(weeklyTarget: 12) == .everyDay)
        #expect(HabitGoal.timesPerWeek(4).weeklyTarget == 4)
        #expect(HabitGoal.everyDay.weeklyTarget == 7)
    }
}

// MARK: - Duraklatma

@Suite("Pausing")
struct PausingTests {
    @Test("The resume day counts as active")
    func resumeDayIsActive() {
        // 18–19 yapıldı, 20–25 duraklatıldı, 26'da devam edildi; 26 ve 27 kaçırıldı.
        let habit = makeHabit(created: day(2026, 12, 18), done: [day(2026, 12, 18), day(2026, 12, 19)],
                              pauses: [PausePeriod(start: day(2026, 12, 20), end: day(2026, 12, 26))])
        #expect(!habit.isPaused(on: day(2026, 12, 26)))
        #expect(habit.isPaused(on: day(2026, 12, 25)))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        // 26 sayılmasaydı sadece 27 kaçırılmış olurdu ve seri 2 kalırdı.
        #expect(streaks.current == 0)
    }

    @Test("Pausing and resuming on the same day leaves history unchanged")
    func sameDay() {
        let original = makeHabit(created: day(2026, 12, 20), done: [day(2026, 12, 20), day(2026, 12, 22)])
        var habit = original
        habit.pause(on: day(2026, 12, 28))
        #expect(habit.openPause == PausePeriod(start: day(2026, 12, 28), end: nil))
        habit.resume(on: day(2026, 12, 28))
        #expect(habit.pauses.isEmpty)
        #expect(habit == original)
    }

    @Test("Pausing twice keeps one open period; resume closes it on the resume day")
    func pauseResume() {
        var habit = makeHabit(created: day(2026, 12, 1), done: [])
        habit.pause(on: day(2026, 12, 20))
        habit.pause(on: day(2026, 12, 22))
        #expect(habit.pauses == [PausePeriod(start: day(2026, 12, 20), end: nil)])
        #expect(habit.isPaused(on: day(2027, 1, 15)))

        habit.resume(on: day(2026, 12, 24))
        #expect(habit.pauses == [PausePeriod(start: day(2026, 12, 20), end: day(2026, 12, 24))])
        #expect(!habit.isPaused(on: day(2026, 12, 24)))
        habit.resume(on: day(2026, 12, 25))
        #expect(habit.pauses.count == 1)
    }

    @Test("Pausing on a day that is already done does not lower the streak")
    func pauseDoneDay() {
        var habit = makeHabit(created: day(2026, 12, 27), done: [day(2026, 12, 27), day(2026, 12, 28)])
        habit.pause(on: day(2026, 12, 28))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.current == 2)
        #expect(streaks.longest == 2)
        #expect(streaks.rate(from: streaks.start, through: streaks.today) == 1)
    }

    @Test("An open pause keeps the streak and the card shows Paused")
    func openPauseKeepsStreak() {
        let habit = makeHabit(created: day(2026, 12, 20), done: (20...25).map { day(2026, 12, $0) },
                              pauses: [PausePeriod(start: day(2026, 12, 26), end: nil)])
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.current == 6)
        #expect(StreakLabels.cardLine(for: habit, today: noon(day(2026, 12, 28)), calendar: turkishCalendar) == "Paused")
    }
}

// MARK: - Beklenen ve özet

@Suite("Expected Today")
struct ExpectedTodayTests {
    let today = day(2026, 12, 30) // çarşamba

    @Test("Summary counts only expected habits: one paused, two done is 2 of 2")
    func twoOfTwo() {
        let paused = makeHabit(created: day(2026, 12, 1), done: [], pauses: [PausePeriod(start: day(2026, 12, 29), end: nil)], name: "A")
        let first = makeHabit(created: day(2026, 12, 1), done: [today], name: "B")
        let second = makeHabit(created: day(2026, 12, 1), done: [today], name: "C")

        let summary = WeekSummary.make(habits: [paused, first, second], today: noon(today), calendar: turkishCalendar)

        #expect(summary.today?.completedColors.count == 2)
        #expect(summary.today?.expectedCount == 2)
        // Duraklatmadan önceki günlerde üçü de bekleniyordu.
        #expect(summary.days[4].expectedCount == 3)
        #expect(summary.habitCount == 3)
    }

    @Test("A weekly habit whose goal is met is not missing on the remaining days")
    func weeklyMet() {
        let weekly = makeHabit(created: day(2026, 12, 1), done: [day(2026, 12, 28), day(2026, 12, 29)], goal: .timesPerWeek(2))
        let streaks = StreakCalculator(habit: weekly, today: today, firstWeekday: 2, timeZone: istanbul)

        #expect(streaks.isExpected(on: day(2026, 12, 28)))   // yapılan gün her zaman sayılır
        #expect(streaks.isExpected(on: day(2026, 12, 29)))
        #expect(!streaks.isExpected(on: today))              // hedef dün doldu

        // Yapılırsa yine sayılır ve özette dilimi olur.
        var doneToday = weekly
        doneToday.completedDays.insert(today)
        let summary = WeekSummary.make(habits: [doneToday], today: noon(today), calendar: turkishCalendar)
        #expect(summary.today?.expectedCount == 1)
        #expect(summary.today?.completedColors.count == 1)
    }

    @Test("Goal 3 never done: Monday to Thursday are not missing, Friday to Sunday are")
    func weeklyNeverDone() {
        // 21–27 Aralık haftası; bugün 28 Aralık.
        let weekly = makeHabit(created: day(2026, 12, 1), done: [], goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: weekly, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        let expected = (21...27).map { streaks.isExpected(on: day(2026, 12, $0)) }
        #expect(expected == [false, false, false, false, true, true, true])
    }

    @Test("A week that meets its goal shows no missing day", arguments: [
        [25, 26, 27], [21, 24, 27], [21, 22, 23], [21, 22, 23, 24, 25, 26, 27],
    ])
    func metWeekNeverMissing(doneDays: [Int]) {
        let weekly = makeHabit(created: day(2026, 12, 1), done: doneDays.map { day(2026, 12, $0) }, goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: weekly, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        for date in 21...27 {
            // Sayılan her gün yapılmış olmalı: eksik yok.
            if streaks.isExpected(on: day(2026, 12, date)) { #expect(doneDays.contains(date), "Dec \(date)") }
        }
    }

    @Test("Done on Monday only: missing from the day the goal becomes unreachable")
    func weeklyPartlyDone() {
        let weekly = makeHabit(created: day(2026, 12, 1), done: [day(2026, 12, 21)], goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: weekly, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        let expected = (21...27).map { streaks.isExpected(on: day(2026, 12, $0)) }
        // Pzt yapıldı; Cum'a kadar 1 + kalan günler ≥ 3; Cmt ve Paz artık yetişilemez.
        #expect(expected == [true, false, false, false, false, true, true])
    }

    @Test("Paused days shrink the days left and the target")
    func weeklyWithPause() {
        // 25–27 duraklatıldı: hafta hedefi min(3, 4) = 3; Pzt–Per'in hiçbiri yapılmadı.
        let weekly = makeHabit(created: day(2026, 12, 1), done: [], goal: .timesPerWeek(3),
                               pauses: [PausePeriod(start: day(2026, 12, 25), end: day(2026, 12, 28))])
        let streaks = StreakCalculator(habit: weekly, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        let expected = (21...27).map { streaks.isExpected(on: day(2026, 12, $0)) }
        #expect(expected == [false, true, true, true, false, false, false])
    }

    @Test("Days before tracking starts are not expected")
    func beforeTrackingStart() {
        // Bugün oluşturuldu: özette önceki günlerde dilimi yok.
        let fresh = makeHabit(created: today, done: [])
        let summary = WeekSummary.make(habits: [fresh], today: noon(today), calendar: turkishCalendar)
        #expect(summary.days.map(\.expectedCount) == [0, 0, 0, 0, 0, 0, 1])

        // Oluşturulmadan önce işaretlenen gün (27) başlangıcı geri çeker; bugün 30 Aralık.
        let backfilled = makeHabit(created: today, done: [day(2026, 12, 27)])
        let other = WeekSummary.make(habits: [backfilled], today: noon(today), calendar: turkishCalendar)
        #expect(other.days.map(\.expectedCount) == [0, 0, 0, 1, 1, 1, 1])
    }

    @Test("Today a weekly habit that can still make it is not counted in x of y")
    func todayWeekly() {
        let weekly = makeHabit(created: day(2026, 12, 1), done: [], goal: .timesPerWeek(3))
        let daily = makeHabit(created: day(2026, 12, 1), done: [])
        #expect(!weekly.isExpected(on: noon(today), today: noon(today), calendar: turkishCalendar))
        #expect(daily.isExpected(on: noon(today), today: noon(today), calendar: turkishCalendar))
    }

    @Test("Large widget and ring count expected habits only")
    func widgetTotals() {
        let paused = makeHabit(created: day(2026, 12, 1), done: [], pauses: [PausePeriod(start: day(2026, 12, 29), end: nil)])
        let daily = makeHabit(created: day(2026, 12, 1), done: [])
        let habits = [paused, daily]
        let expected = habits.filter { $0.isExpected(on: noon(today), today: noon(today), calendar: turkishCalendar) }.count
        #expect(expected == 1)
    }

    @Test("Today widget puts paused habits last and counts +N in that order")
    func todayOrder() {
        let paused: [PausePeriod] = [PausePeriod(start: day(2026, 12, 29), end: nil)]
        let a = makeHabit(created: day(2026, 12, 1), done: [], pauses: paused, name: "A")
        let b = makeHabit(created: day(2026, 12, 1), done: [], name: "B")
        let c = makeHabit(created: day(2026, 12, 1), done: [], pauses: paused, name: "C")
        let d = makeHabit(created: day(2026, 12, 1), done: [], name: "D")

        let ordered = WidgetRules.todayOrder([a, b, c, d], today: noon(today), calendar: turkishCalendar)
        #expect(ordered.map(\.name) == ["B", "D", "A", "C"])

        let (shown, overflow) = WidgetRules.visible(ordered, limit: 3)
        #expect(shown.map(\.name) == ["B", "D", "A"])
        #expect(overflow == 1)
    }

    @Test("Card line shows weekly progress and week streak")
    func cardLine() {
        let weekly = makeHabit(created: day(2026, 12, 14),
                               done: [day(2026, 12, 14), day(2026, 12, 15), day(2026, 12, 21), day(2026, 12, 22), day(2026, 12, 28)],
                               goal: .timesPerWeek(2))
        #expect(StreakLabels.cardLine(for: weekly, today: noon(today), calendar: turkishCalendar) == "2-week streak · 1/2 this week")
        #expect(StreakLabels.shortUnit(for: weekly, today: noon(today), calendar: turkishCalendar) == "wk")

        let fresh = makeHabit(created: today, done: [], goal: .timesPerWeek(3))
        #expect(StreakLabels.cardLine(for: fresh, today: noon(today), calendar: turkishCalendar) == "0/3 this week")
    }
}

// MARK: - Oranlar

@Suite("Goal Rates")
struct GoalRateTests {
    @Test("Daily rate leaves paused days out")
    func dailyPaused() {
        // 19–28 Aralık: 10 gün, 2'si duraklatılmış, 4 yapıldı → 4 / 8.
        let habit = makeHabit(created: day(2026, 12, 19), done: [day(2026, 12, 19), day(2026, 12, 20), day(2026, 12, 25), day(2026, 12, 28)],
                              pauses: [PausePeriod(start: day(2026, 12, 22), end: day(2026, 12, 24))])
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.rate(from: streaks.start, through: streaks.today) == 0.5)
    }

    @Test("Weekly rate credits up to the target each week")
    func weekly() {
        // Hedef 2. 14–20: 3 yapıldı (2 sayılır), 21–27: 1 yapıldı → 3 / 4. Bugün pazar 27.
        let habit = makeHabit(created: day(2026, 12, 14),
                              done: [day(2026, 12, 14), day(2026, 12, 15), day(2026, 12, 16), day(2026, 12, 21)],
                              goal: .timesPerWeek(2))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 27), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.rate(from: streaks.start, through: streaks.today) == 0.75)
    }

    @Test("The current week's target is limited to the days so far")
    func currentWeek() {
        // Hedef 3, bugün pazartesi ve yapıldı: geçen 1 aktif gün → hedef 1, oran %100.
        let habit = makeHabit(created: day(2026, 12, 28), done: [day(2026, 12, 28)], goal: .timesPerWeek(3))
        let streaks = StreakCalculator(habit: habit, today: day(2026, 12, 28), firstWeekday: 2, timeZone: istanbul)
        #expect(streaks.rate(from: streaks.start, through: streaks.today) == 1)
    }

    @Test("A week split by the month counts its share of the target")
    func partialWeek() {
        // Hedef 3. 30 Kasım–6 Aralık haftası; Aralık'ta 6 aktif gün → hedefin 6/7'si (≈2.57). Aralık'ta 1 yapıldı.
        let habit = makeHabit(created: day(2026, 11, 30), done: [day(2026, 11, 30), day(2026, 12, 2)], goal: .timesPerWeek(3))
        let rate = habit.completionRate(inMonthOf: noon(day(2026, 12, 3)), today: noon(day(2026, 12, 6)), calendar: turkishCalendar)
        #expect(abs(rate - 1 / (3.0 * 6 / 7)) < 0.0001)
    }
}

// MARK: - Hatırlatıcılar

@Suite("Reminders With Goals")
struct ReminderGoalTests {
    private func now(_ day: CalendarDay, hour: Int) -> Date {
        day.date(timeZone: istanbul).addingTimeInterval(Double(hour) * 3600)
    }

    @Test("A paused habit gets no reminders while the pause is open")
    func paused() {
        var habit = makeHabit(created: day(2026, 12, 1), done: [], pauses: [PausePeriod(start: day(2026, 12, 27), end: nil)])
        habit.reminder = Reminder(hour: 9, minute: 0, weekdays: Set(1...7))
        let other = { () -> Habit in
            var habit = makeHabit(created: day(2026, 12, 1), done: [], name: "Other")
            habit.reminder = Reminder(hour: 9, minute: 0, weekdays: Set(1...7))
            return habit
        }()

        let plan = ReminderPlanner.plan(habits: [habit, other], now: now(day(2026, 12, 28), hour: 8), timeZone: istanbul, firstWeekday: 2)
        #expect(plan.allSatisfy { $0.habitID == other.id })
        #expect(plan.count == ReminderPlanner.maxDays)
    }

    @Test("Days after a met weekly goal are skipped until the next week")
    func weeklyMet() {
        // Hedef 2; pazartesi ve salı (bugün) yapıldı. Çarşamba–pazar atlanır, 4 Ocak pazartesi gelir.
        var habit = makeHabit(created: day(2026, 12, 1), done: [day(2026, 12, 28), day(2026, 12, 29)], goal: .timesPerWeek(2))
        habit.reminder = Reminder(hour: 9, minute: 0, weekdays: Set(1...7))

        let plan = ReminderPlanner.plan(habits: [habit], now: now(day(2026, 12, 29), hour: 8), timeZone: istanbul, firstWeekday: 2)
        #expect(plan.first?.day == day(2027, 1, 4))
        #expect(!plan.contains { $0.day >= day(2026, 12, 30) && $0.day <= day(2027, 1, 3) })
    }

    @Test("A weekly habit that has not met its goal is reminded on the remaining days")
    func weeklyNotMet() {
        var habit = makeHabit(created: day(2026, 12, 1), done: [day(2026, 12, 28)], goal: .timesPerWeek(2))
        habit.reminder = Reminder(hour: 9, minute: 0, weekdays: Set(1...7))

        let plan = ReminderPlanner.plan(habits: [habit], now: now(day(2026, 12, 29), hour: 8), timeZone: istanbul, firstWeekday: 2)
        #expect(plan.first?.day == day(2026, 12, 29))
    }
}

// MARK: - Kalıcılık ve ekranlar

@MainActor
@Suite("Goals And Pauses In The App")
struct GoalAppTests {
    @Test("Goal and pauses survive saving and fetching")
    func persistence() async throws {
        let container = AppContainer(inMemory: true)
        let repository = container.habitRepository
        let pauses = [PausePeriod(start: day(2026, 12, 1), end: day(2026, 12, 5)), PausePeriod(start: day(2026, 12, 20), end: nil)]
        let habit = makeHabit(created: day(2026, 11, 1), done: [day(2026, 11, 2)], goal: .timesPerWeek(4), pauses: pauses)

        try await repository.saveHabit(habit)
        let fetched = try #require(try await repository.fetchHabits().first)
        #expect(fetched.goal == .timesPerWeek(4))
        #expect(fetched.pauses == pauses)

        try await repository.setPauses([], id: habit.id)
        #expect(try await repository.fetchHabits().first?.pauses == [])
    }

    @Test("Setting pauses does not overwrite days marked elsewhere")
    func setPausesKeepsDays() async throws {
        let container = AppContainer(inMemory: true)
        let repository = container.habitRepository
        let habit = makeHabit(created: day(2026, 11, 1), done: [])
        try await repository.saveHabit(habit)
        // Widget gibi başka bir yerden işaretlendi.
        try await repository.toggleCompletion(id: habit.id, on: noon(day(2026, 12, 27)))

        try await repository.setPauses([PausePeriod(start: day(2026, 12, 28), end: nil)], id: habit.id)

        let fetched = try #require(try await repository.fetchHabits().first)
        #expect(fetched.pauses.count == 1)
        #expect(fetched.completedDays.count == 1)
    }

    @Test("Detail pauses from today and resuming the same day removes the pause")
    func detailPause() async {
        let habit = Habit(name: "Run", icon: "star", color: .green, createdAt: .now.addingTimeInterval(-10 * 86_400))
        let repository = FakeHabitRepository(habits: [habit])
        let detail = HabitDetailViewModel(habit: habit, repository: repository, permission: FakeNotificationPermission())

        await detail.pause()
        #expect(detail.isPaused)
        #expect(detail.pausedSince != nil)
        #expect(repository.storedHabits.first?.pauses.count == 1)

        await detail.resume()
        #expect(!detail.isPaused)
        #expect(repository.storedHabits.first?.pauses.isEmpty == true)
    }

    @Test("Detail shows weekly progress and the week unit")
    func detailWeekly() {
        let habit = Habit(name: "Run", icon: "star", color: .green, goal: .timesPerWeek(3))
        let detail = HabitDetailViewModel(habit: habit, repository: FakeHabitRepository(habits: [habit]), permission: FakeNotificationPermission())
        #expect(detail.streakUnit == "week streak")
        #expect(detail.weekProgress?.hasSuffix("of 3 this week") == true)
    }

    @Test("Form saves the weekly goal and notes a goal change only when editing")
    func formGoal() async {
        let repository = FakeHabitRepository()
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())
        let create = HabitFormViewModel(mode: .create, repository: repository, addHabitUseCase: useCase, permission: FakeNotificationPermission())
        create.name = "Swim"
        create.isWeekly = true
        create.increaseTimesPerWeek()
        #expect(create.timesPerWeek == 4)
        #expect(!create.showsGoalChangeNote)
        #expect(await create.save())
        #expect(repository.storedHabits.first?.goal == .timesPerWeek(4))

        let saved = repository.storedHabits[0]
        let edit = HabitFormViewModel(mode: .edit(saved), repository: repository, addHabitUseCase: useCase, permission: FakeNotificationPermission())
        #expect(edit.isWeekly)
        #expect(!edit.showsGoalChangeNote)
        edit.isWeekly = false
        #expect(edit.showsGoalChangeNote)
        #expect(edit.draft.goal == .everyDay)

        for _ in 0..<10 { edit.increaseTimesPerWeek() }
        #expect(edit.timesPerWeek == 6)
        for _ in 0..<10 { edit.decreaseTimesPerWeek() }
        #expect(edit.timesPerWeek == 1)
    }
}
