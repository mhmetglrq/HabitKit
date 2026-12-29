//
//  KilimArchive.swift
//  HabitKit
//

import Foundation

/// Bu hafta canlı hesaplanır; biten haftalar saklanır ve sonradan değişmez.
// NEDEN saklanıyor? Sonradan bir alışkanlık silinse, eklense ya da hedefi değişse eski kilimler
// yeniden hesaplanıp kare kaybetmesin. Sadece kullanıcının elle düzenlediği günün satırı yenilenir.
@MainActor
final class KilimArchive {
    /// Hiç saklanmış hafta yokken geçmişten doldurulan en fazla hafta.
    nonisolated static let backfillLimit = 12

    private let repository: KilimRepository
    private let calendar: Calendar

    init(repository: KilimRepository, calendar: Calendar = .current) {
        self.repository = repository
        self.calendar = calendar
    }

    /// Eksik biten haftaları kaydeder; saklanan haftaları yeniden eskiye döndürür.
    func refresh(habits: [Habit], now: Date) async throws -> [KilimWeek] {
        let stored = try await repository.fetchWeeks()
        let missing = Self.missingWeeks(
            stored: stored.map(\.weekStart), habits: habits,
            today: CalendarDay(now, timeZone: calendar.timeZone),
            firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone
        )
        if !missing.isEmpty {
            try await repository.saveWeeks(missing)
        }
        return (stored + missing).sorted { $0.weekStart > $1.weekStart }
    }

    /// Bir gün elle değiştirildi (işaretlendi ya da geri alındı).
    func dayEdited(_ date: Date, habits: [Habit], now: Date) async throws {
        let stored = try await repository.fetchWeeks()
        if let week = Self.edit(
            day: CalendarDay(date, timeZone: calendar.timeZone), stored: stored, habits: habits,
            today: CalendarDay(now, timeZone: calendar.timeZone),
            firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone
        ) {
            try await repository.saveWeeks([week])
        }
    }

    // MARK: - Saf kurallar

    /// Kaydedilecek biten haftalar.
    // NEDEN iki sınır? İlk kayıtta geçmişin tamamı değil son 12 hafta dokunur. Sonrasında uygulama
    // haftalarca açılmasa da son saklanan haftadan bugüne aradaki haftaların hepsi kaydedilir.
    // Hiç işaret olmayan hafta kaydedilmez.
    nonisolated static func missingWeeks(
        stored: [CalendarDay], habits: [Habit], today: CalendarDay,
        firstWeekday: Int, timeZone: TimeZone = .current
    ) -> [KilimWeek] {
        let current = KilimWeaver.weekStart(containing: today, firstWeekday: firstWeekday)
        let storedSet = Set(stored)
        let earliest = stored.max().map { $0.adding(days: 7) } ?? current.adding(days: -7 * backfillLimit)
        var result: [KilimWeek] = []
        var start = current.adding(days: -7)
        while start >= earliest {
            if !storedSet.contains(start), KilimWeaver.hasMarks(weekStarting: start, habits: habits) {
                result.append(KilimWeaver.week(starting: start, habits: habits, today: today,
                                               firstWeekday: firstWeekday, timeZone: timeZone))
            }
            start = start.adding(days: -7)
        }
        return result
    }

    /// Elle düzenlenen gün için güncellenecek hafta; gerek yoksa nil.
    nonisolated static func edit(
        day: CalendarDay, stored: [KilimWeek], habits: [Habit], today: CalendarDay,
        firstWeekday: Int, timeZone: TimeZone = .current
    ) -> KilimWeek? {
        let start = KilimWeaver.weekStart(containing: day, firstWeekday: firstWeekday)
        // Bu hafta canlı hesaplanıyor.
        guard start < KilimWeaver.weekStart(containing: today, firstWeekday: firstWeekday) else { return nil }
        if var week = stored.first(where: { $0.weekStart == start }) {
            // Sadece o günün satırı; haftanın diğer günleri saklandığı gibi kalır.
            guard let row = week.row(of: day) else { return nil }
            week.rows[row] = KilimWeaver.row(on: day, habits: habits, today: today,
                                             firstWeekday: firstWeekday, timeZone: timeZone)
            return week
        }
        // Saklanmamış hafta (işaretsiz olduğu için atlanmıştı): kaybedilecek kare yok, tamamı hesaplanır.
        guard KilimWeaver.hasMarks(weekStarting: start, habits: habits) else { return nil }
        return KilimWeaver.week(starting: start, habits: habits, today: today,
                                firstWeekday: firstWeekday, timeZone: timeZone)
    }
}
