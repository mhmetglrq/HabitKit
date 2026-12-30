//
//  BackupTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
@testable import HabitKit

private let day = CalendarDay(year: 2026, month: 12, day: 29)

@MainActor
private func makeStore(habits: [Habit] = [], kilims: [KilimWeek] = []) async throws -> (SwiftDataBackupStore, ModelContainer) {
    let container = try HabitStore.makeInMemoryContainer()
    let repository = SwiftDataHabitRepository(container: container)
    for habit in habits {
        try await repository.saveHabit(habit)
        try await repository.setArchived(habit.archivedOn, pauses: habit.pauses, id: habit.id)
    }
    try await SwiftDataKilimRepository(container: container).saveWeeks(kilims)
    return (SwiftDataBackupStore(container: container), container)
}

private func sampleHabits() -> [Habit] {
    let created = Date(timeIntervalSince1970: 1_790_000_000)
    let run = Habit(id: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!, name: "Run", details: "5k", icon: "figure.run", color: .green, createdAt: created,
                    completedDays: [day, day.adding(days: -1), day.adding(days: -3)],
                    reminder: Reminder(hour: 8, minute: 30, weekdays: [2, 4, 6]), goal: .timesPerWeek(3),
                    pauses: [PausePeriod(start: day.adding(days: -20), end: day.adding(days: -15))])
    let read = Habit(id: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!, name: "Read", icon: "book", color: .orange, createdAt: created.addingTimeInterval(10),
                     completedDays: [day.adding(days: -2)], archivedOn: day.adding(days: -1))
    return [run, read]
}

private let sampleKilims = [
    KilimWeek(weekStart: CalendarDay(year: 2026, month: 12, day: 14), patternID: "seeds", rows: [9, 9, 4, 0, 9, 9, 9]),
    KilimWeek(weekStart: CalendarDay(year: 2026, month: 12, day: 21), patternID: "star", rows: [9, 9, 9, 9, 9, 9, 9]),
]

@MainActor
@Suite("Backup")
struct BackupTests {

    @Test("Export and import into an empty device brings back habits, days, archive and kilims")
    func roundTrip() async throws {
        let (source, _) = try await makeStore(habits: sampleHabits(), kilims: sampleKilims)
        let data = try await source.snapshot(now: day.date()).encoded()

        let (target, container) = try await makeStore()
        let plan = try await target.plan(for: try BackupDocument.decode(data))
        #expect(plan.newHabits.count == 2)
        #expect(plan.newKilims.count == 2)
        try await target.apply(plan)

        let habits = try await SwiftDataHabitRepository(container: container).fetchHabits()
        #expect(habits == sampleHabits())
        let kilims = try await SwiftDataKilimRepository(container: container).fetchWeeks().sorted { $0.weekStart < $1.weekStart }
        #expect(kilims == sampleKilims)
    }

    @Test("Import only adds: existing fields, days and kilims stay; missing days are added")
    func importNeverRemoves() async throws {
        var mine = sampleHabits()[0]
        mine.name = "Morning run"
        mine.completedDays = [day.adding(days: -7)]
        let myKilim = KilimWeek(weekStart: sampleKilims[1].weekStart, patternID: "star", rows: [1, 0, 0, 0, 0, 0, 0])
        let other = Habit(name: "Water", icon: "drop", color: .blue)
        let (store, container) = try await makeStore(habits: [mine, other], kilims: [myKilim])

        let (source, _) = try await makeStore(habits: sampleHabits(), kilims: sampleKilims)
        let document = try await source.snapshot(now: .now)
        let plan = try await store.plan(for: document)
        #expect(plan.newHabits.map(\.name) == ["Read"])
        #expect(plan.addedDays[mine.id] == sampleHabits()[0].completedDays)
        #expect(plan.newKilims.map(\.weekStart) == [sampleKilims[0].weekStart])
        #expect(plan.summary == "1 new habit\n3 days added to 1 habit you have\n1 past kilim\n\nNothing on this device is removed or changed.")

        try await store.apply(plan)
        let habits = try await SwiftDataHabitRepository(container: container).fetchHabits()
        #expect(habits.map(\.name) == ["Morning run", "Water", "Read"])
        #expect(habits[0].completedDays == sampleHabits()[0].completedDays.union([day.adding(days: -7)]))
        #expect(habits[1] == other)
        let kilims = try await SwiftDataKilimRepository(container: container).fetchWeeks()
        #expect(kilims.first { $0.weekStart == myKilim.weekStart } == myKilim)
        #expect(kilims.count == 2)

        // İkinci kez içe aktarmak bir şey değiştirmez.
        let again = try await store.plan(for: document)
        #expect(again.isEmpty)
        #expect(again.summary.hasPrefix("Everything in this backup is already on this device."))
    }

    @Test("Files that aren't backups or come from a newer version are refused")
    func invalidFiles() throws {
        #expect(throws: BackupError.notABackup) { try BackupDocument.decode(Data("{}".utf8)) }
        #expect(throws: BackupError.notABackup) { try BackupDocument.decode(Data("not json".utf8)) }
        var newer = BackupDocument(exportedAt: .now, habits: [], kilims: [])
        newer.version = BackupDocument.currentVersion + 1
        #expect(throws: BackupError.newerVersion) { try BackupDocument.decode(try newer.encoded()) }
    }

    @Test("Settings shows the summary first and writes only after confirming")
    func settingsConfirmsImport() async throws {
        let (source, _) = try await makeStore(habits: sampleHabits())
        let data = try await source.snapshot(now: .now).encoded()
        let (store, container) = try await makeStore()
        var imported = 0
        let viewModel = SettingsViewModel(store: store, autoBackup: nil, permission: FakeNotificationPermission(),
                                          onImported: { imported += 1 })

        await viewModel.prepareImport(data: data)
        #expect(viewModel.pendingImport?.newHabits.count == 2)
        #expect(try await SwiftDataHabitRepository(container: container).fetchHabits().isEmpty)

        viewModel.cancelImport()
        #expect(try await SwiftDataHabitRepository(container: container).fetchHabits().isEmpty)

        await viewModel.prepareImport(data: data)
        await viewModel.confirmImport()
        #expect(try await SwiftDataHabitRepository(container: container).fetchHabits().count == 2)
        #expect(imported == 1)
        #expect(viewModel.message == "Backup imported.")

        await viewModel.prepareImport(data: Data("{}".utf8))
        #expect(viewModel.pendingImport == nil)
        #expect(viewModel.errorMessage == "This file isn't a Kilim backup.")
    }
}

@MainActor
@Suite("Auto backup", .serialized)
final class AutoBackupTests {
    let folder: URL

    init() {
        folder = FileManager.default.temporaryDirectory.appending(path: "AutoBackupTests-\(UUID().uuidString)")
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    @Test("Writes one backup a day and keeps the last 7")
    func dailyAndPruned() async throws {
        let (store, _) = try await makeStore(habits: sampleHabits(), kilims: sampleKilims)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for offset in 1...8 {
            let name = "\(AutoBackup.filePrefix)\(day.adding(days: -offset).string).json"
            try Data("{}".utf8).write(to: folder.appending(path: name))
        }
        let url = folder
        let backup = AutoBackup(store: store, folder: { url }, now: { day.date().addingTimeInterval(3600) })

        #expect(await backup.runIfNeeded())
        #expect(await backup.runIfNeeded() == false)

        let names = try AutoBackup.backups(in: folder).map(\.lastPathComponent)
        #expect(names.count == 7)
        #expect(names.last == "\(AutoBackup.filePrefix)\(day.string).json")
        #expect(names.first == "\(AutoBackup.filePrefix)\(day.adding(days: -6).string).json")
        let written = try BackupDocument.decode(Data(contentsOf: folder.appending(path: names.last!)))
        #expect(written.domainHabits == sampleHabits())
        #expect(await backup.status() == .last(day.date()))
    }

    @Test("With iCloud off nothing is written and nothing fails")
    func iCloudOff() async throws {
        let (store, _) = try await makeStore(habits: sampleHabits())
        let backup = AutoBackup(store: store, folder: { nil })
        #expect(await backup.runIfNeeded() == false)
        #expect(await backup.status() == .unavailable)
    }
}
