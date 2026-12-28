//
//  HabitEntity+Mapper.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation

extension HabitEntity {

    convenience init(from habit: Habit) {
        self.init(id: habit.id,
                  name: habit.name,
                  details: habit.details,
                  icon: habit.icon,
                  colorRaw: habit.color.rawValue,
                  createdAt: habit.createdAt,
                  completionDays: habit.completedDays.sorted().map(\.string))
        setReminder(habit.reminder)
    }

    // completionDates'e yazılmaz: V1'den kalan yedek, dokunulmadan kalır.
    func update(from habit: Habit) {
        name = habit.name
        details = habit.details
        icon = habit.icon
        colorRaw = habit.color.rawValue
        completionDays = habit.completedDays.sorted().map(\.string)
        setReminder(habit.reminder)
    }

    private func setReminder(_ reminder: Reminder?) {
        reminderMinutes = reminder?.minutesOfDay ?? -1
        reminderWeekdays = reminder?.weekdayMask ?? 0
    }

    var days: Set<CalendarDay> {
        get {
            // Normalde store açılırken dönüştürülmüş olur; olmadıysa eski alandan okunur ki gün kaybolmasın.
            guard daysMigrated else {
                return Set(completionDates.map { CalendarDay.fromLegacyMidnight($0) })
            }
            return Set(completionDays.compactMap(CalendarDay.init(string:)))
        }
    }

    func toDomain() -> Habit {
        Habit(id: id,
              name: name,
              details: details,
              icon: icon,
              color: HabitColor(rawValue: colorRaw) ?? .blue,
              createdAt: createdAt,
              completedDays: days,
              reminder: Reminder(minutesOfDay: reminderMinutes, weekdayMask: reminderWeekdays))
    }
}
