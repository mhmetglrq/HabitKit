//
//  SampleData.swift
//  HabitKit
//

import Foundation

#if DEBUG

// Ekran görüntüleri için tekrarlanabilir veri. NEDEN rastgele değil? Her çalıştırmada aynı
// görüntü çıksın ki tasarımla ve önceki ekran görüntüleriyle karşılaştırılabilsin.
nonisolated enum SampleData {
    static let launchArgument = "-ui-testing-sample-data"

    /// "1", "3", "5", "long", "goals" (haftalık hedef, duraklatma, tek gün kaçırma),
    /// "fresh" (bugün eklenmiş), "kilim-full" (bu hafta her gün hepsi yapılmış) ya da
    /// "kilim-last" (aynısı, ama bugün Water eksik: dokununca satır tamamlanır).
    static func habits(variant: String, today: Date = .now, calendar: Calendar = .current) -> [Habit] {
        let running = make("Running", icon: "figure.run", color: .green, streak: 13, density: 0.62, seed: 1,
                           details: "5 km before work", order: 0, today: today, calendar: calendar)
        var reading = make("Reading", icon: "book.fill", color: .orange, streak: 6, density: 0.8, seed: 2,
                           details: "20 pages", order: 1, today: today, calendar: calendar)
        reading.reminder = Reminder(hour: 21, minute: 30, weekdays: Set(1...7))
        let water = make("Water", icon: "drop.fill", color: .blue, streak: 0, density: 0.4, seed: 3,
                         details: "", order: 2, today: today, calendar: calendar)

        let todayDay = CalendarDay(today, timeZone: calendar.timeZone)
        let weekStart = KilimWeaver.weekStart(containing: todayDay, firstWeekday: calendar.firstWeekday)
        func weaveThisWeek(_ habits: [Habit], skippingToday name: String?) -> [Habit] {
            habits.map { habit in
                var habit = habit
                var day = weekStart
                while day <= todayDay {
                    if day == todayDay && habit.name == name {
                        habit.completedDays.remove(day)
                    } else {
                        habit.completedDays.insert(day)
                    }
                    day = day.adding(days: 1)
                }
                return habit
            }
        }

        switch variant {
        case "1":
            return [running]
        case "fresh":
            // İlk hafta: takip bugün başladı, geçmiş yok.
            return [running, reading, water].enumerated().map { order, habit in
                Habit(name: habit.name, details: habit.details, icon: habit.icon, color: habit.color,
                      createdAt: calendar.startOfDay(for: today).addingTimeInterval(Double(order)),
                      completedDays: habit.name == "Running" ? [todayDay] : [], reminder: habit.reminder)
            }
        case "kilim-full":
            return weaveThisWeek([running, reading, water], skippingToday: nil)
        case "kilim-last":
            return weaveThisWeek([running, reading, water], skippingToday: "Water")
        case "5":
            return [running, reading, water,
                    make("Meditate", icon: "brain.head.profile", color: .purple, streak: 3, density: 0.5, seed: 4,
                         details: "10 minutes", order: 3, today: today, calendar: calendar),
                    make("Stretch", icon: "figure.cooldown", color: .pink, streak: 0, density: 0.3, seed: 5,
                         details: "", order: 4, today: today, calendar: calendar)]
        case "long":
            return [running,
                    make("Practice Spanish vocabulary before breakfast", icon: "character.book.closed.fill",
                         color: .mint, streak: 21, density: 0.7, seed: 6,
                         details: "Twenty new words with flashcards, then a short review of yesterday's list",
                         order: 1, today: today, calendar: calendar),
                    water]
        case "goals":
            // Tek gün kaçırılmış: seri bozulmaz.
            var tolerant = running
            tolerant.completedDays.remove(todayDay.adding(days: -3))
            var weekly = reading
            weekly.goal = .timesPerWeek(3)
            // Geçen ay bir hafta ve dört gün öncesinden beri duraklatılmış.
            var paused = make("Meditate", icon: "brain.head.profile", color: .purple, streak: 3, density: 0.5, seed: 4,
                              details: "10 minutes", order: 3, today: today, calendar: calendar)
            paused.completedDays = paused.completedDays.filter { $0 < todayDay.adding(days: -4) || $0 > todayDay }
            for offset in 0..<4 { paused.completedDays.insert(todayDay.adding(days: -8 - offset)) }
            paused.completedDays = paused.completedDays.filter { $0 < todayDay.adding(days: -30) || $0 >= todayDay.adding(days: -23) }
            paused.pauses = [PausePeriod(start: todayDay.adding(days: -30), end: todayDay.adding(days: -23)),
                             PausePeriod(start: todayDay.adding(days: -4), end: nil)]
            return [tolerant, weekly, water, paused]
        default:
            return [running, reading, water]
        }
    }

    private static func make(
        _ name: String, icon: String, color: HabitColor, streak: Int, density: Double, seed: UInt64,
        details: String, order: Int, today: Date, calendar: Calendar
    ) -> Habit {
        let todayStart = calendar.startOfDay(for: today)
        var generator = SeededGenerator(seed: seed)
        var completions = Set<Date>()

        for offset in 0..<400 {
            let isDone: Bool
            if offset < streak {
                isDone = true
            } else if offset == streak || (streak == 0 && offset == 1) {
                // Seri tam istenen uzunlukta kalsın diye bir önceki gün boş. Seri 0 ise dün de
                // boş olmalı; yoksa bugün yapılmamış olsa da dünden 1 günlük seri sayılır.
                isDone = false
            } else {
                isDone = Double(generator.next() % 1000) / 1000 < density
            }
            if isDone, let date = calendar.date(byAdding: .day, value: -offset, to: todayStart) {
                completions.insert(date)
            }
        }

        // Liste createdAt'e göre sıralanıyor; sıra korunsun diye her alışkanlık bir saniye sonra.
        let createdAt = calendar.date(byAdding: .day, value: -400, to: todayStart)!.addingTimeInterval(Double(order))
        return Habit(name: name, details: details, icon: icon, color: color, createdAt: createdAt, completions: completions)
    }
}

/// Basit SplitMix64; sadece tekrarlanabilir örnek veri için.
nonisolated struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
#endif
