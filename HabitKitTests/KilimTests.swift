//
//  KilimTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
@testable import HabitKit

/// Fake: saklanan haftalar bellekte.
@MainActor
final class FakeKilimRepository: KilimRepository {
    private(set) var weeks: [CalendarDay: KilimWeek] = [:]
    private(set) var saveCount = 0

    init(weeks: [KilimWeek] = []) {
        for week in weeks { self.weeks[week.weekStart] = week }
    }

    func fetchWeeks() async throws -> [KilimWeek] { Array(weeks.values) }

    func saveWeeks(_ weeks: [KilimWeek]) async throws {
        saveCount += 1
        for week in weeks { self.weeks[week.weekStart] = week }
    }
}

// Pazartesi başlayan haftalar; bugün 31 Aralık 2026 perşembe.
private let monday = 2
private let sunday = 1
private let weekStart = CalendarDay(year: 2026, month: 12, day: 28)
private let thursday = CalendarDay(year: 2026, month: 12, day: 31)

private func day(_ offset: Int, from base: CalendarDay = weekStart) -> CalendarDay { base.adding(days: offset) }

private func habit(_ name: String, days: [CalendarDay], createdAt: CalendarDay? = nil,
                   goal: HabitGoal = .everyDay, pauses: [PausePeriod] = []) -> Habit {
    let created = createdAt ?? days.min() ?? weekStart.adding(days: -100)
    return Habit(name: name, icon: "star", color: .green, createdAt: created.date(),
                 completedDays: Set(days), goal: goal, pauses: pauses)
}

private var testCalendar: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .current
    calendar.firstWeekday = monday
    return calendar
}

@Suite("Kilim rules")
struct KilimRuleTests {

    @Test("Woven cells per row round down, weave at least one for any done habit, and fill only when all are done",
          arguments: [
            (0, 3, 0), (1, 3, 3), (2, 3, 6), (3, 3, 9),
            (1, 2, 4), (1, 5, 1), (4, 5, 7), (1, 10, 1), (9, 10, 8), (1, 1, 9),
          ])
    func cellsPerRow(done: Int, expected: Int, cells: Int) {
        #expect(KilimWeaver.cells(done: done, expected: expected, dayEnded: true) == cells)
        #expect(KilimWeaver.cells(done: done, expected: expected, dayEnded: false) == cells)
    }

    @Test("Rows weave from the center out: 4, 3, 5, 2, 6, 1, 7, 0, 8")
    func weaveFromCenter() {
        #expect(KilimPattern.weaveOrder == [4, 3, 5, 2, 6, 1, 7, 0, 8])
        func woven(_ count: Int) -> [Int] {
            let week = KilimWeek(weekStart: weekStart, patternID: "eye", rows: Array(repeating: count, count: 7))
            return (0..<9).filter { week.isWoven(row: 2, column: $0) }
        }
        #expect(woven(0) == [])
        #expect(woven(1) == [4])
        #expect(woven(2) == [3, 4])
        #expect(woven(3) == [3, 4, 5])
        #expect(woven(6) == [1, 2, 3, 4, 5, 6])
        #expect(woven(8) == [0, 1, 2, 3, 4, 5, 6, 7])
        #expect(woven(9) == Array(0..<9))
    }

    @Test("A day with nothing expected is woven only after it ends")
    func nothingExpected() {
        #expect(KilimWeaver.cells(done: 0, expected: 0, dayEnded: true) == 9)
        #expect(KilimWeaver.cells(done: 0, expected: 0, dayEnded: false) == 0)
    }

    @Test("The week starts on the region's first weekday, which is the bottom row")
    func weekStartFollowsRegion() {
        #expect(KilimWeaver.weekStart(containing: thursday, firstWeekday: monday) == weekStart)
        #expect(KilimWeaver.weekStart(containing: weekStart, firstWeekday: monday) == weekStart)
        #expect(KilimWeaver.weekStart(containing: thursday, firstWeekday: sunday) == day(-1))
        #expect(KilimWeaver.weekStart(containing: day(-1), firstWeekday: monday) == day(-7))

        let first = habit("Run", days: [weekStart])
        let week = KilimWeaver.week(starting: weekStart, habits: [first], today: thursday, firstWeekday: monday)
        #expect(week.rows[0] == 9)
        #expect(week.row(of: weekStart) == 0)
        #expect(week.row(of: thursday) == 3)
    }

    @Test("Patterns come in the design file's order, 9 by 7, and the third is River")
    func patterns() {
        #expect(KilimPattern.all.map(\.id) == ["eye", "hourglass", "river", "steps", "seeds", "star"])
        #expect(KilimPattern.all.map(\.name) == ["Eye", "Hourglass", "River", "Steps", "Seeds", "Star"])
        for pattern in KilimPattern.all {
            #expect(pattern.cells.count == 7)
            #expect(pattern.cells.allSatisfy { $0.count == 9 })
        }
        // Tasarımda en alttaki satır (pazartesi) desenin 0. satırı.
        let steps = KilimPattern.pattern(id: "steps")
        #expect(steps.cells[0] == Array(repeating: .purple, count: 9))
        #expect(steps.cells[3] == [.purple, .pink, .yellow, .red, .red, .red, .yellow, .pink, .purple])
        #expect(KilimPattern.pattern(id: "unknown").id == "eye")
    }

    @Test("In tinted widgets each pattern uses three opacity tiers, the background is the dimmest, the main motif the brightest, and neighbours of different colors never share a tier")
    func accentedTiers() {
        #expect(KilimPattern.accentedTiers == [0.58, 0.78, 1.0])
        for pattern in KilimPattern.all {
            let rows = KilimPattern.rows, columns = KilimPattern.columns
            var used = Set<Int>()
            for row in 0..<rows {
                for column in 0..<columns {
                    let tier = pattern.accentedTier(row: row, column: column)
                    used.insert(tier)
                    for (r, c) in [(row + 1, column), (row, column + 1)] where r < rows && c < columns {
                        if pattern.color(row: r, column: c) != pattern.color(row: row, column: column) {
                            #expect(pattern.accentedTier(row: r, column: c) != tier,
                                    "\(pattern.id) row \(row) column \(column)")
                        }
                    }
                }
            }
            #expect(used == Set([0, 1, 2]), "\(pattern.id)")
            // Köşe her desende zemin değil (Hourglass), ama en sık renk hep en sönük kademe.
            let counts = Dictionary(grouping: pattern.cells.flatMap { $0 }, by: { $0 }).mapValues(\.count)
            let background = counts.max { $0.value < $1.value }!.key
            for row in 0..<rows {
                for column in 0..<columns where pattern.color(row: row, column: column) == background {
                    #expect(pattern.accentedOpacity(row: row, column: column) == 0.58)
                }
            }
        }
        // Ana motif en parlak: Star'da yıldız (yeşil), Hourglass'ta kum saati (turuncu).
        #expect(KilimPattern.pattern(id: "star").accentedOpacity(row: 3, column: 0) == 1.0)
        #expect(KilimPattern.pattern(id: "hourglass").accentedOpacity(row: 0, column: 4) == 1.0)
        // Eye: yeşil zemin, turuncu halka, mor halka, sarı merkez.
        let eye = KilimPattern.pattern(id: "eye")
        let eyeTiers: [Int] = (0..<4).map { eye.accentedTier(row: $0, column: 4) }
        #expect(eyeTiers == [0, 2, 1, 2])
    }

    @Test("In the large widget the kilim cells stay square, stretch at most 10% and fit the space",
          arguments: [CGSize(width: 306, height: 190), CGSize(width: 306, height: 154),
                      CGSize(width: 306, height: 260), CGSize(width: 200, height: 300)])
    func widgetCellSize(space: CGSize) {
        let cell = KilimGrid.cellSize(in: space, gapRatio: 0.2, maxStretch: 0.1)
        let gap = cell.width * 0.2
        #expect(cell.height >= cell.width)
        #expect(cell.height <= cell.width * 1.1 + 0.0001)
        #expect(cell.width * 9 + gap * 8 <= space.width + 0.0001)
        #expect(cell.height * 7 + gap * 6 <= space.height + 0.0001)
        // Bir yönde alanı doldurur: ya genişlik ya yükseklik sınırda.
        let usesWidth = abs(cell.width * 9 + gap * 8 - space.width) < 0.01
        let usesHeight = abs(cell.height * 7 + gap * 6 - space.height) < 0.01
        #expect(usesWidth || usesHeight)
    }

    @Test("Patterns rotate weekly in order, and the week's pattern doesn't depend on Sunday or Monday start")
    func rotation() {
        let ids = (0..<8).map { KilimPattern.pattern(forWeekStarting: weekStart.adding(days: 7 * $0)).id }
        #expect(ids == ["eye", "hourglass", "river", "steps", "seeds", "star", "eye", "hourglass"])
        #expect(KilimPattern.pattern(forWeekStarting: day(-7)).id == "star")
        #expect(KilimPattern.pattern(forWeekStarting: day(-1)).id == "eye")
    }

    @Test("This week: done days weave, today isn't pre-filled, future rows stay empty")
    func liveWeek() {
        let run = habit("Run", days: [day(0), day(1), day(2), thursday])
        let read = habit("Read", days: [day(0), day(2)])
        let water = habit("Water", days: [day(0)])
        let week = KilimWeaver.week(starting: weekStart, habits: [run, read, water], today: thursday, firstWeekday: monday)
        #expect(week.rows == [9, 3, 6, 3, 0, 0, 0])
        #expect(week.wovenCount == 21)
        #expect(!week.isComplete)
        #expect(week.patternID == "eye")

        let nothingToday = habit("Run", days: [day(0)])
        let rows = KilimWeaver.week(starting: weekStart, habits: [nothingToday], today: thursday, firstWeekday: monday).rows
        #expect(rows[3] == 0)
    }

    @Test("In the app's first week, days before tracking started count as woven")
    func firstWeek() {
        // Çarşamba eklendi, çarşamba yapıldı, bugün (perşembe) henüz değil.
        let run = habit("Run", days: [day(2)], createdAt: day(2))
        let week = KilimWeaver.week(starting: weekStart, habits: [run], today: thursday, firstWeekday: monday)
        #expect(week.rows == [9, 9, 9, 0, 0, 0, 0])
    }

    @Test("Paused habits and weekly goals already met don't hold a row back")
    func expectedRules() {
        let daily = habit("Run", days: [day(0), day(1), day(2)])
        // 2 kez haftalık, pazartesi ve salı yapıldı: çarşamba beklenmiyor.
        let weekly = habit("Read", days: [day(0), day(1)], createdAt: day(-30), goal: .timesPerWeek(2))
        // Salıdan beri duraklatılmış.
        let paused = habit("Water", days: [day(0)], createdAt: day(-30),
                           pauses: [PausePeriod(start: day(1), end: nil)])
        let week = KilimWeaver.week(starting: weekStart, habits: [daily, weekly, paused], today: thursday, firstWeekday: monday)
        #expect(week.rows[0] == 9)
        #expect(week.rows[1] == 9)
        #expect(week.rows[2] == 9)
    }

    @Test("Weeks with marks are found by date range")
    func hasMarks() {
        let run = habit("Run", days: [day(-1)])
        #expect(KilimWeaver.hasMarks(weekStarting: day(-7), habits: [run]))
        #expect(!KilimWeaver.hasMarks(weekStarting: weekStart, habits: [run]))
    }
}

@Suite("Kilim archive")
struct KilimArchiveRuleTests {

    private func everyDay(weeksBack: Int, skippingWeeks skipped: Set<Int> = []) -> Habit {
        var days: [CalendarDay] = []
        for week in 1...weeksBack where !skipped.contains(week) {
            for offset in 0..<7 { days.append(weekStart.adding(days: -7 * week + offset)) }
        }
        return habit("Run", days: days, createdAt: weekStart.adding(days: -7 * weeksBack))
    }

    @Test("History fills at most the last 12 finished weeks and skips weeks without marks")
    func backfillLimit() {
        let run = everyDay(weeksBack: 20, skippingWeeks: [3, 5])
        let weeks = KilimArchive.missingWeeks(stored: [], habits: [run], today: thursday, firstWeekday: monday)
        let starts = Set(weeks.map(\.weekStart))
        #expect(weeks.count == 10)
        #expect(!starts.contains(weekStart))
        #expect(!starts.contains(weekStart.adding(days: -21)))
        #expect(starts.contains(weekStart.adding(days: -7 * 12)))
        #expect(!starts.contains(weekStart.adding(days: -7 * 13)))
        #expect(weeks.allSatisfy { $0.rows == Array(repeating: 9, count: 7) })
        // Her hafta kendi sırasındaki desenle.
        #expect(weeks.first { $0.weekStart == weekStart.adding(days: -7) }?.patternID == "star")
    }

    @Test("Weeks the app wasn't opened are all saved, back to the last saved week")
    func gapAfterLongAbsence() {
        let run = everyDay(weeksBack: 30)
        let lastSaved = weekStart.adding(days: -7 * 25)
        let weeks = KilimArchive.missingWeeks(stored: [lastSaved], habits: [run], today: thursday, firstWeekday: monday)
        #expect(weeks.count == 24)
        #expect(Set(weeks.map(\.weekStart)).contains(weekStart.adding(days: -7 * 24)))
        #expect(!Set(weeks.map(\.weekStart)).contains(lastSaved))
    }

    @Test("Editing a day in a saved week changes only that day's row")
    func editUpdatesOneRow() {
        let lastWeek = weekStart.adding(days: -7)
        let saved = KilimWeek(weekStart: lastWeek, patternID: "star", rows: [9, 0, 5, 9, 9, 9, 9])
        // Salı (row 1) elle işaretlendi; çarşambanın saklanan 5 karesi yeniden hesaplanmaz.
        let run = habit("Run", days: (0..<7).map { lastWeek.adding(days: $0) }, createdAt: lastWeek.adding(days: -30))
        let edited = KilimArchive.edit(day: lastWeek.adding(days: 1), stored: [saved], habits: [run],
                                       today: thursday, firstWeekday: monday)
        #expect(edited == KilimWeek(weekStart: lastWeek, patternID: "star", rows: [9, 9, 5, 9, 9, 9, 9]))

        var undone = run
        undone.completedDays.remove(lastWeek.adding(days: 4))
        let afterUndo = KilimArchive.edit(day: lastWeek.adding(days: 4), stored: [saved], habits: [undone],
                                          today: thursday, firstWeekday: monday)
        #expect(afterUndo?.rows == [9, 0, 5, 9, 0, 9, 9])
        #expect(afterUndo?.patternID == "star")
    }

    @Test("Edits in this week aren't saved, and unsaved weeks are saved whole once they have marks")
    func editOutsideSavedWeeks() {
        let run = habit("Run", days: [thursday, day(-10)])
        #expect(KilimArchive.edit(day: thursday, stored: [], habits: [run], today: thursday, firstWeekday: monday) == nil)
        let created = KilimArchive.edit(day: day(-10), stored: [], habits: [run], today: thursday, firstWeekday: monday)
        #expect(created?.weekStart == day(-14))
        let empty = habit("Run", days: [thursday])
        #expect(KilimArchive.edit(day: day(-10), stored: [], habits: [empty], today: thursday, firstWeekday: monday) == nil)
    }
}

@MainActor
@Suite("Kilim archive storage")
struct KilimArchiveStorageTests {

    @Test("Saved weeks don't change when habits are deleted, added or get a new goal")
    func savedWeeksAreStable() async throws {
        let repository = FakeKilimRepository()
        let archive = KilimArchive(repository: repository, calendar: testCalendar)
        let lastWeek = weekStart.adding(days: -7)
        let run = habit("Run", days: (0..<7).map { lastWeek.adding(days: $0) }, createdAt: lastWeek)
        let read = habit("Read", days: [lastWeek], createdAt: lastWeek)
        let now = thursday.date().addingTimeInterval(12 * 3600)

        let first = try await archive.refresh(habits: [run, read], now: now)
        #expect(first.map(\.rows) == [[9, 4, 4, 4, 4, 4, 4]])

        var weekly = run
        weekly.goal = .timesPerWeek(1)
        let newcomer = habit("Water", days: [], createdAt: lastWeek)
        let second = try await archive.refresh(habits: [weekly, newcomer], now: now)
        #expect(second == first)
        #expect(repository.saveCount == 1)
    }

    @Test("SwiftData keeps weeks and replaces a week with the same start")
    func swiftDataRoundTrip() async throws {
        let container = try HabitStore.makeInMemoryContainer()
        let repository = SwiftDataKilimRepository(container: container)
        let a = KilimWeek(weekStart: weekStart.adding(days: -7), patternID: "star", rows: [9, 9, 9, 9, 9, 9, 1])
        let b = KilimWeek(weekStart: weekStart.adding(days: -14), patternID: "seeds", rows: [0, 1, 2, 3, 4, 5, 6])
        try await repository.saveWeeks([a, b])
        var changed = a
        changed.rows[6] = 9
        try await repository.saveWeeks([changed])
        let weeks = try await repository.fetchWeeks().sorted { $0.weekStart > $1.weekStart }
        #expect(weeks == [changed, b])
    }

    @Test("Toggling a past day through the app updates the saved row after the write")
    func decoratorReportsToggledDay() async throws {
        let lastWeek = weekStart.adding(days: -7)
        let base = FakeHabitRepository(habits: [habit("Run", days: [lastWeek], createdAt: lastWeek.adding(days: -30))])
        let kilims = FakeKilimRepository(weeks: [KilimWeek(weekStart: lastWeek, patternID: "star", rows: [9, 0, 0, 0, 0, 0, 0])])
        let archive = KilimArchive(repository: kilims, calendar: testCalendar)
        let now = thursday.date().addingTimeInterval(12 * 3600)
        let repository = WritesObservingHabitRepository(base: base, onWrite: {}, onToggle: { date in
            let habits = try! await base.fetchHabits()
            try? await archive.dayEdited(date, habits: habits, now: now)
        })
        let id = try #require(try await base.fetchHabits().first?.id)

        try await repository.toggleCompletion(id: id, on: lastWeek.adding(days: 2).date().addingTimeInterval(3600))

        #expect(kilims.weeks[lastWeek]?.rows == [9, 0, 9, 0, 0, 0, 0])
    }
}

@MainActor
@Suite("Kilim on Today")
struct KilimTodayTests {
    private let now = thursday.date().addingTimeInterval(15 * 3600)

    private func makeViewModel(_ habits: [Habit], archive: FakeKilimRepository? = nil)
    async -> (HabitListViewModel, FakeHabitRepository) {
        let archive = archive ?? FakeKilimRepository()
        let repository = FakeHabitRepository(habits: habits)
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService(isPro: true))
        let viewModel = HabitListViewModel(
            repository: repository, addHabitUseCase: useCase,
            kilimArchive: KilimArchive(repository: archive, calendar: testCalendar),
            calendar: testCalendar, now: { [now] in now }
        )
        await viewModel.load()
        return (viewModel, repository)
    }

    private func threeHabits(doneToday: Int) -> [Habit] {
        (0..<3).map { index in
            habit("H\(index)", days: [day(0), day(1), day(2)] + (index < doneToday ? [thursday] : []), createdAt: day(-30))
        }
    }

    @Test("Marking weaves squares and undoing takes them back")
    func undo() async throws {
        let (viewModel, _) = await makeViewModel(threeHabits(doneToday: 0))
        #expect(viewModel.currentKilim.rows[3] == 0)
        let first = viewModel.habits[0]
        await viewModel.toggleToday(first)
        #expect(viewModel.currentKilim.rows[3] == 3)
        #expect(viewModel.todayProgress == (1, 3))
        await viewModel.toggleToday(first)
        #expect(viewModel.currentKilim.rows[3] == 0)
        #expect(viewModel.celebration == nil)
    }

    @Test("Rapid taps while writes are pending always leave the right count")
    func rapidTaps() async throws {
        let (viewModel, repository) = await makeViewModel(threeHabits(doneToday: 0))
        repository.isGateClosed = true
        let habits = viewModel.habits
        // 0, 1, 2 işaretlenir, 1 geri alınır, 1 tekrar işaretlenir, 2 geri alınır.
        var tasks: [Task<Void, Never>] = []
        for index in [0, 1, 2, 1, 1, 2] {
            tasks.append(Task { await viewModel.toggleToday(habits[index]) })
            await Task.yield()
        }
        #expect(viewModel.currentKilim.rows[3] == 6)
        repository.isGateClosed = false
        repository.openGate()
        for task in tasks { await task.value }
        #expect(viewModel.currentKilim.rows[3] == 6)
        await viewModel.load()
        #expect(viewModel.currentKilim.rows[3] == 6)
        #expect(viewModel.habits.filter { $0.completedDays.contains(thursday) }.count == 2)
    }

    @Test("Finishing today's row celebrates the row; loading never celebrates")
    func rowCelebration() async throws {
        let (viewModel, _) = await makeViewModel(threeHabits(doneToday: 2))
        #expect(viewModel.celebration == nil)
        #expect(viewModel.kilimMessage == "Finish 1 more to complete Thursday's row.")
        await viewModel.toggleToday(viewModel.habits[2])
        #expect(viewModel.celebration?.kind == .row)
        #expect(viewModel.celebration?.row == 3)
        #expect(viewModel.kilimMessage == "Thursday's row is woven.")
    }

    @Test("Filling the last row of the week celebrates the week")
    func weekCelebration() async throws {
        let sundayNoon = weekStart.adding(days: 6).date().addingTimeInterval(12 * 3600)
        let habits = (0..<2).map { index in
            habit("H\(index)", days: (0..<6).map { day($0) } + (index == 0 ? [day(6)] : []), createdAt: day(-30))
        }
        let repository = FakeHabitRepository(habits: habits)
        let viewModel = HabitListViewModel(
            repository: repository,
            addHabitUseCase: AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService(isPro: true)),
            calendar: testCalendar, now: { sundayNoon }
        )
        await viewModel.load()
        await viewModel.toggleToday(viewModel.habits[1])
        #expect(viewModel.currentKilim.isComplete)
        #expect(viewModel.celebration?.kind == .week)
        #expect(viewModel.kilimMessage == "This week's kilim is complete.")
    }

    @Test("Opening the app saves last week to the collection")
    func loadArchivesLastWeek() async throws {
        let archive = FakeKilimRepository()
        let habits = [habit("Run", days: [day(-7), day(-3), thursday], createdAt: day(-7))]
        let (viewModel, _) = await makeViewModel(habits, archive: archive)
        #expect(viewModel.pastKilims.map(\.weekStart) == [day(-7)])
        #expect(viewModel.pastKilims.first?.rows == [9, 0, 0, 0, 9, 0, 0])
        #expect(archive.weeks.count == 1)
    }

    @Test("A day with nothing due says it fills in when the day ends")
    func nothingDueMessage() async throws {
        let paused = habit("Run", days: [day(0)], createdAt: day(-30), pauses: [PausePeriod(start: day(1), end: nil)])
        let (viewModel, _) = await makeViewModel([paused])
        #expect(viewModel.todayProgress == (0, 0))
        #expect(viewModel.kilimMessage == "Nothing due today. This row fills in when the day ends.")
        #expect(viewModel.currentKilim.rows == [9, 9, 9, 0, 0, 0, 0])
    }
}
