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
        weeklyTarget = habit.goal.weeklyTarget
        setPauses(habit.pauses)
        archivedDay = habit.archivedOn?.string ?? ""
    }

    /// Sadece formda düzenlenen alanlar.
    // NEDEN günler, duraklatmalar ve arşiv yok? Form açıkken widget ya da bildirim başka bir context'ten
    // gün işaretleyebiliyor; formdaki eski kopya kaydedilince bu işaretler eziliyordu. Günler
    // toggleCompletion, duraklatmalar setPauses ile yazılır. completionDates'e de yazılmaz:
    // V1'den kalan yedek, dokunulmadan kalır.
    func update(from habit: Habit) {
        name = habit.name
        details = habit.details
        icon = habit.icon
        colorRaw = habit.color.rawValue
        setReminder(habit.reminder)
        weeklyTarget = habit.goal.weeklyTarget
    }

    private func setReminder(_ reminder: Reminder?) {
        reminderMinutes = reminder?.minutesOfDay ?? -1
        reminderWeekdays = reminder?.weekdayMask ?? 0
    }

    // NEDEN iki paralel dizi? Şema V2'de böyle tanımlandı (C2); yeni bir şema geçişi gerekmesin.
    // Açık uçlu dönemin bitişi boş metin.
    func setPauses(_ pauses: [PausePeriod]) {
        pauseStarts = pauses.map(\.start.string)
        pauseEnds = pauses.map { $0.end?.string ?? "" }
    }

    var pauses: [PausePeriod] {
        zip(pauseStarts, pauseEnds).compactMap { start, end in
            guard let start = CalendarDay(string: start) else { return nil }
            return PausePeriod(start: start, end: CalendarDay(string: end))
        }
        .sorted { $0.start < $1.start }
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
              reminder: Reminder(minutesOfDay: reminderMinutes, weekdayMask: reminderWeekdays),
              goal: HabitGoal(weeklyTarget: weeklyTarget),
              pauses: pauses,
              archivedOn: CalendarDay(string: archivedDay))
    }
}
