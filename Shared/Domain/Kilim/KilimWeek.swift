//
//  KilimWeek.swift
//  HabitKit
//

import Foundation

/// Bir haftanın kilimi: gün başına dokunan kare sayısı.
nonisolated struct KilimWeek: Equatable, Identifiable, Sendable {
    let weekStart: CalendarDay
    let patternID: String
    /// 7 eleman, 0...9; 0 = haftanın ilk günü (en alttaki satır).
    var rows: [Int]

    var id: CalendarDay { weekStart }
    var pattern: KilimPattern { KilimPattern.pattern(id: patternID) }
    var wovenCount: Int { rows.reduce(0, +) }
    static let cellCount = KilimPattern.columns * KilimPattern.rows
    var isComplete: Bool { rows.allSatisfy { $0 == KilimPattern.columns } }

    /// Satırlar ortadan kenarlara dokunur; saklanan veri sadece kare sayısı.
    func isWoven(row: Int, column: Int) -> Bool {
        KilimPattern.weaveRank[column] < rows[row]
    }

    func day(at row: Int) -> CalendarDay { weekStart.adding(days: row) }

    /// Günün satırı; gün bu haftada değilse nil.
    func row(of day: CalendarDay) -> Int? {
        let row = weekStart.days(to: day)
        return (0..<KilimPattern.rows).contains(row) ? row : nil
    }
}

/// Kilim kuralları. Bütün ekranlar ve widget sadece buradan okur.
nonisolated enum KilimWeaver {
    /// Bir satırda dokunan kare.
    // NEDEN aşağı yuvarlama ve en az 1? Satır ancak bütün beklenenler yapılınca dolsun; ama
    // yapılan tek alışkanlık da görünsün. Beklenen alışkanlığı olmayan gün (duraklatılmış,
    // hedefi dolmuş, takip başlamamış) eksik değil; gün bitince dolu sayılır, bugün baştan dolu
    // görünmez.
    static func cells(done: Int, expected: Int, dayEnded: Bool) -> Int {
        let columns = KilimPattern.columns
        guard expected > 0 else { return dayEnded ? columns : 0 }
        if done >= expected { return columns }
        if done <= 0 { return 0 }
        return max(1, columns * done / expected)
    }

    /// `day`ın içinde olduğu haftanın ilk günü; `firstWeekday` 1 = pazar.
    static func weekStart(containing day: CalendarDay, firstWeekday: Int) -> CalendarDay {
        day.adding(days: -((day.weekday - firstWeekday + 7) % 7))
    }

    /// Haftanın kilimi, alışkanlıkların bugünkü haliyle. Bugünden sonraki günler boş.
    static func week(
        starting start: CalendarDay, habits: [Habit], today: CalendarDay,
        firstWeekday: Int, timeZone: TimeZone = .current, patternID: String? = nil
    ) -> KilimWeek {
        let calculators = habits.map {
            StreakCalculator(habit: $0, today: today, firstWeekday: firstWeekday, timeZone: timeZone)
        }
        let rows = (0..<KilimPattern.rows).map { offset in
            row(on: start.adding(days: offset), calculators: calculators, today: today)
        }
        return KilimWeek(
            weekStart: start,
            patternID: patternID ?? KilimPattern.pattern(forWeekStarting: start).id,
            rows: rows
        )
    }

    /// Tek günün satırı.
    static func row(on day: CalendarDay, habits: [Habit], today: CalendarDay,
                    firstWeekday: Int, timeZone: TimeZone = .current) -> Int {
        let calculators = habits.map {
            StreakCalculator(habit: $0, today: today, firstWeekday: firstWeekday, timeZone: timeZone)
        }
        return row(on: day, calculators: calculators, today: today)
    }

    private static func row(on day: CalendarDay, calculators: [StreakCalculator], today: CalendarDay) -> Int {
        guard day <= today else { return 0 }
        // Yapılan gün her zaman beklenen sayılıyor (isExpected), done ≤ expected.
        let expected = calculators.filter { $0.isExpected(on: day) }.count
        let done = calculators.filter { $0.habit.completedDays.contains(day) }.count
        return cells(done: done, expected: expected, dayEnded: day < today)
    }

    /// Kilim kartındaki ve büyük widget'taki cümle.
    static func message(week: KilimWeek, done: Int, expected: Int, today: Date) -> String {
        let weekday = today.formatted(.dateTime.weekday(.wide))
        if week.isComplete { return "This week's kilim is complete." }
        if expected == 0 { return "Nothing due today. This row fills in when the day ends." }
        if done >= expected { return "\(weekday)'s row is woven." }
        return "Finish \(expected - done) more to complete \(weekday)'s row."
    }

    /// Bugün yapılan ve beklenen alışkanlık sayısı ("2 of 3 woven").
    static func progress(habits: [Habit], today: CalendarDay, firstWeekday: Int,
                         timeZone: TimeZone = .current) -> (done: Int, expected: Int) {
        let done = habits.filter { $0.completedDays.contains(today) }.count
        let expected = habits.filter {
            StreakCalculator(habit: $0, today: today, firstWeekday: firstWeekday, timeZone: timeZone).isExpected(on: today)
        }.count
        return (done, expected)
    }

    /// O hafta herhangi bir alışkanlık işaretlenmiş mi.
    static func hasMarks(weekStarting start: CalendarDay, habits: [Habit]) -> Bool {
        let end = start.adding(days: KilimPattern.rows)
        return habits.contains { habit in habit.completedDays.contains { $0 >= start && $0 < end } }
    }
}
