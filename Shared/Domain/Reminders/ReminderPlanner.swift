//
//  ReminderPlanner.swift
//  HabitKit
//

import Foundation

/// Planlanmış tek bir bildirim: bir alışkanlığın bir günü.
nonisolated struct PlannedReminder: Hashable, Sendable {
    let habitID: UUID
    let day: CalendarDay
    let hour: Int
    let minute: Int
    let body: String

    var id: String { ReminderPlanner.id(habitID: habitID, day: day) }

    /// Bekleyen bildirimle karşılaştırmak için: saat ya da metin değişince yeniden kurulur.
    var signature: String { "\(day.string) \(hour):\(minute) \(body)" }
}

/// Hangi bildirimlerin kurulacağına karar verir. Saf: sistemle konuşmaz.
// NEDEN tek tek günler, tekrarlayan tetikleyici değil? Yapılmış günün bildirimi gelmesin ve
// iOS'un 64 bekleyen bildirim sınırı bütün alışkanlıklar arasında paylaşılsın diye.
nonisolated enum ReminderPlanner {
    static let idPrefix = "reminder."
    static let maxDays = 60
    // 64 sınırının altında pay bırakılıyor.
    static let maxNotifications = 60

    static func id(habitID: UUID, day: CalendarDay) -> String {
        "\(idPrefix)\(habitID.uuidString).\(day.string)"
    }

    static func body(for name: String, isLast: Bool) -> String {
        isLast ? "Time for \(name). Open the app to keep your reminders coming." : "Time for \(name)."
    }

    /// `firstWeekday`: haftalık hedefin haftası için (1 = pazar).
    static func plan(habits: [Habit], now: Date = .now, timeZone: TimeZone = .current,
                     firstWeekday: Int = Calendar.current.firstWeekday) -> [PlannedReminder] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let clock = calendar.dateComponents([.hour, .minute], from: now)
        let nowMinutes = clock.hour! * 60 + clock.minute!
        let today = CalendarDay(now, timeZone: timeZone)

        let streaks = Dictionary(uniqueKeysWithValues: habits.map {
            ($0.id, StreakCalculator(habit: $0, today: today, firstWeekday: firstWeekday, timeZone: timeZone))
        })

        var slots: [(day: CalendarDay, minutes: Int, habit: Habit)] = []
        for offset in 0..<maxDays {
            let day = today.adding(days: offset)
            for habit in habits {
                guard let reminder = habit.reminder,
                      reminder.weekdays.contains(day.weekday),
                      // Bugünün saati geçtiyse ya da tam şu ansa kurulmaz.
                      offset > 0 || reminder.minutesOfDay > nowMinutes,
                      !habit.completedDays.contains(day),
                      // Duraklatılmış gün ve haftalık hedefi dolmuş haftanın kalan günleri.
                      streaks[habit.id]?.needsReminder(on: day) ?? true else { continue }
                slots.append((day, reminder.minutesOfDay, habit))
            }
        }

        let chosen = slots
            .sorted { ($0.day, $0.minutes, $0.habit.id.uuidString) < ($1.day, $1.minutes, $1.habit.id.uuidString) }
            .prefix(maxNotifications)

        return chosen.enumerated().map { index, slot in
            // Son bildirim: uygulama açılmazsa bundan sonrası planlanmamış.
            PlannedReminder(
                habitID: slot.habit.id,
                day: slot.day,
                hour: slot.minutes / 60,
                minute: slot.minutes % 60,
                body: body(for: slot.habit.name, isLast: index == chosen.count - 1)
            )
        }
    }
}
