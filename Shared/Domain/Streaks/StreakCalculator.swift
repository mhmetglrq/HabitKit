//
//  StreakCalculator.swift
//  HabitKit
//

import Foundation

/// Seri, oran, haftalık ilerleme ve "bugün bekleniyor mu" kurallarının tek kaynağı.
// NEDEN tek yer? Kart, detay, özet ve widget'lar aynı sayıyı göstermeli; kural iki yerde
// yazılırsa biri değişip öbürü unutulur.
//
// Kurallar:
// - Günlük: bugün yapılmadıysa nötr, duraklatılmış (ve yapılmamış) gün atlanır, tek kaçırma seriyi bozmaz,
//   üst üste iki kaçırma bitirir (aradaki duraklatılmış günler araya girmiş sayılmaz).
// - Haftalık: içinde olunan hafta hedefe ulaştıysa +1, ulaşmadıysa nötr. Biten haftalarda
//   ulaşmayan hafta seriyi bitirir. Haftanın hedefi = min(hedef, o haftanın aktif günleri).
nonisolated struct StreakCalculator {
    enum Unit: Sendable { case day, week }

    let habit: Habit
    let today: CalendarDay
    /// 1 = pazar; kullanıcının bölge ayarından.
    let firstWeekday: Int
    /// Takibin başladığı gün.
    let start: CalendarDay

    // Gün indeksleri `start`tan itibaren: 0 = start, count - 1 = bugün.
    private let count: Int
    private let done: [Bool]
    private let paused: [Bool]
    private let startNumber: Int

    /// `timeZone`: oluşturulma anının hangi güne düştüğü için.
    init(habit: Habit, today: CalendarDay, firstWeekday: Int, timeZone: TimeZone = .current) {
        self.habit = habit
        self.today = today
        self.firstWeekday = firstWeekday

        // NEDEN en erken gün? Kullanıcı oluşturmadan önceki günleri de işaretleyebiliyor;
        // başlangıcı sadece createdAt alsaydık oran 1'i geçebilirdi.
        let earliestPast = habit.completedDays.filter { $0 <= today }.min()
        let start = min(CalendarDay(habit.createdAt, timeZone: timeZone), earliestPast ?? today, today)
        self.start = start
        let startNumber = start.dayNumber
        let count = today.dayNumber - startNumber + 1
        self.startNumber = startNumber
        self.count = count

        var done = Array(repeating: false, count: count)
        for day in habit.completedDays {
            let index = day.dayNumber - startNumber
            if index >= 0 && index < count { done[index] = true }
        }
        var paused = Array(repeating: false, count: count)
        for period in habit.effectivePauses {
            let from = max(0, period.start.dayNumber - startNumber)
            let to = min(count, period.end.map { $0.dayNumber - startNumber } ?? count)
            // NEDEN yapılan gün hariç? Yapılmış bir günü duraklatmak seriyi düşürmesin (bugün yapıp
            // sonra duraklatan kullanıcı serisinin azaldığını görüyordu). Yapılan gün her zaman aktif.
            if from < to { for index in from..<to where !done[index] { paused[index] = true } }
        }
        self.done = done
        self.paused = paused
    }

    /// `calendar`: saat dilimi ve hafta başı için. Gün hesabı yine miladi.
    init(habit: Habit, today: Date, calendar: Calendar) {
        self.init(habit: habit, today: CalendarDay(today, timeZone: calendar.timeZone),
                  firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone)
    }

    var unit: Unit { habit.goal.isWeekly ? .week : .day }

    // MARK: - Seri

    var current: Int {
        habit.goal.isWeekly ? currentWeekly : currentDaily
    }

    var longest: Int {
        habit.goal.isWeekly ? longestWeekly : longestDaily
    }

    private var currentDaily: Int {
        var streak = 0
        var misses = 0
        for index in stride(from: count - 1, through: 0, by: -1) {
            if paused[index] { continue }
            if done[index] {
                streak += 1
                misses = 0
            } else if index == count - 1 {
                continue // Bugün henüz bitmedi: nötr.
            } else {
                misses += 1
                if misses == 2 { break }
            }
        }
        return streak
    }

    private var longestDaily: Int {
        var longest = 0
        var run = 0
        var misses = 0
        for index in 0..<count {
            if paused[index] { continue }
            if done[index] {
                run += 1
                misses = 0
                longest = max(longest, run)
            } else if index < count - 1 {
                misses += 1
                if misses >= 2 { run = 0 }
            }
        }
        return longest
    }

    private var currentWeekly: Int {
        var streak = 0
        for (offset, week) in weeks.reversed().enumerated() {
            if week.target == 0 { continue }
            if week.done >= week.target {
                streak += 1
            } else if offset == 0 {
                continue // İçinde olunan hafta henüz bitmedi: nötr.
            } else {
                break
            }
        }
        return streak
    }

    private var longestWeekly: Int {
        var longest = 0
        var run = 0
        let all = weeks
        for (offset, week) in all.enumerated() where week.target > 0 {
            if week.done >= week.target {
                run += 1
                longest = max(longest, run)
            } else if offset < all.count - 1 {
                run = 0
            }
        }
        return longest
    }

    // MARK: - Haftalar

    private struct Week {
        /// Haftanın ilk gününün indeksi; ilk hafta için negatif olabilir.
        let first: Int
        let target: Int
        let done: Int
    }

    /// Takibin başladığı haftadan içinde olunan haftaya kadar.
    private var weeks: [Week] {
        var result: [Week] = []
        var first = -offsetInWeek(0)
        while first < count {
            result.append(week(startingAt: first))
            first += 7
        }
        return result
    }

    private func week(startingAt first: Int) -> Week {
        var active = 0
        var doneCount = 0
        for index in first..<(first + 7) where index >= 0 && isActive(index) {
            active += 1
            if index < count && done[index] { doneCount += 1 }
        }
        return Week(first: first, target: min(habit.goal.weeklyTarget, active), done: doneCount)
    }

    /// Takip başlamış ve duraklatılmamış gün. Gelecek günler açık duraklatmaya göre.
    private func isActive(_ index: Int) -> Bool {
        guard index >= 0 else { return false }
        if index < count { return !paused[index] }
        return !habit.isPaused(on: day(at: index))
    }

    private func day(at index: Int) -> CalendarDay {
        start.adding(days: index)
    }

    /// Günün haftası içindeki sırası; 0 = haftanın ilk günü.
    private func offsetInWeek(_ index: Int) -> Int {
        // 1970-01-01 perşembeydi (weekday 5).
        let weekday = ((startNumber + index) % 7 + 7 + 4) % 7 + 1
        return (weekday - firstWeekday + 7) % 7
    }

    private func index(of day: CalendarDay) -> Int { day.dayNumber - startNumber }

    /// İçinde olunan haftada yapılan ve hedef. Hedef, haftanın aktif günleriyle sınırlı.
    var thisWeek: (done: Int, target: Int) {
        let week = week(startingAt: (count - 1) - offsetInWeek(count - 1))
        return (week.done, week.target)
    }

    // MARK: - Oran

    /// Verilen aralıkta (takip başlangıcı ve bugünle sınırlanır) yapılma oranı, 0...1.
    func rate(from first: CalendarDay, through last: CalendarDay) -> Double {
        let from = max(0, index(of: first))
        let to = min(count - 1, index(of: last))
        guard from <= to else { return 0 }
        return habit.goal.isWeekly ? weeklyRate(from: from, through: to) : dailyRate(from: from, through: to)
    }

    private func dailyRate(from: Int, through to: Int) -> Double {
        var active = 0
        var doneCount = 0
        for index in from...to where !paused[index] {
            active += 1
            if done[index] { doneCount += 1 }
        }
        return active == 0 ? 0 : min(1, Double(doneCount) / Double(active))
    }

    // NEDEN haftanın hedefi aralığa bölünüyor? Ay haftanın ortasında başlayıp bitebilir; ayın
    // içindeki kısım hedefin o kadarından sorumlu. İçinde olunan hafta geçen günlerle sınırlı:
    // pazartesi hedef 3'ken oran %0 görünmesin.
    private func weeklyRate(from: Int, through to: Int) -> Double {
        var targetSum = 0.0
        var creditSum = 0.0
        var first = from - offsetInWeek(from)
        while first <= to {
            let weekEnd = min(first + 6, count - 1)
            var weekActive = 0
            var periodActive = 0
            var periodDone = 0
            for index in max(first, 0)...weekEnd where !paused[index] {
                weekActive += 1
                if index >= from && index <= to {
                    periodActive += 1
                    if done[index] { periodDone += 1 }
                }
            }
            if weekActive > 0 && periodActive > 0 {
                let weekTarget = Double(min(habit.goal.weeklyTarget, weekActive))
                let periodTarget = weekTarget * Double(periodActive) / Double(weekActive)
                targetSum += periodTarget
                creditSum += min(Double(periodDone), periodTarget)
            }
            first += 7
        }
        return targetSum == 0 ? 0 : min(1, creditSum / targetSum)
    }

    // MARK: - Beklenen

    /// O gün özet, widget ve kilim toplamlarında sayılır mı. Yapıldıysa her zaman sayılır.
    /// Yapılmadıysa sadece gerçekten eksikse: takip başlamış, duraklatılmamış ve (haftalık
    /// hedefte) hedefe artık yetişilemiyor.
    // NEDEN "yetişilemiyorsa"? Hedef 3 olan alışkanlık pazartesi yapılmadı diye eksik görünmesin;
    // hafta sonunda tutturulursa o hafta hiç eksik görünmez. Hiç yapılmazsa son üç gün eksik sayılır.
    func isExpected(on day: CalendarDay) -> Bool {
        if habit.completedDays.contains(day) { return true }
        let target = index(of: day)
        guard target >= 0, isActive(target) else { return false }
        guard habit.goal.isWeekly else { return true }

        let first = target - offsetInWeek(target)
        let week = week(startingAt: first)
        let doneBefore = (max(first, 0)..<max(max(first, 0), min(target, count))).filter { done[$0] }.count
        let activeAfter = ((target + 1)..<(first + 7)).filter { isActive($0) }.count
        return doneBefore + activeAfter < week.target
    }

    // MARK: - Hatırlatıcı

    /// O gün hatırlatıcı kurulur mu: duraklatılmamış ve haftalık hedef o günden önce dolmamış.
    // NEDEN isExpected'dan ayrı? Hatırlatıcı, hedefe hâlâ yetişilebilecek günlerde de gelmeli;
    // özet ise sadece kesin eksikleri sayıyor.
    func needsReminder(on day: CalendarDay) -> Bool {
        if habit.completedDays.contains(day) { return true }
        if habit.isPaused(on: day) { return false }
        guard habit.goal.isWeekly else { return true }

        let target = index(of: day)
        guard target >= 0 else { return true }
        let first = target - offsetInWeek(target)
        let week = week(startingAt: first)
        // Gelecek haftalarda henüz yapılan yok; aralık boş kalabilir.
        let doneBefore = (max(first, 0)..<max(max(first, 0), min(target, count)))
            .filter { done[$0] && !paused[$0] }.count
        return doneBefore < week.target
    }
}
