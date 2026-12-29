//
//  StoreMigrationTests.swift
//  HabitKitTests
//

import Foundation
import SwiftData
import Testing
@testable import HabitKit

// Gerçek SQLite dosyalarıyla, her test kendi geçici klasöründe.
@MainActor
@Suite("Store Migration", .serialized)
final class StoreMigrationTests {
    struct InjectedFailure: Error {}

    let root: URL
    let locations: StoreLocations

    // Swift Testing her test için yeni bir örnek oluşturur; bitince geçici klasör silinsin.
    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(path: "StoreMigrationTests-\(UUID().uuidString)")
        locations = StoreLocations(
            legacyStore: root.appending(path: "App/Library/Application Support/default.store"),
            groupStore: root.appending(path: "Group/Library/Application Support/HabitKit.store"),
            migrationMarker: root.appending(path: "Group/Library/Application Support/migration-complete")
        )
    }

    // MARK: - Yardımcılar

    private func habit(_ name: String, daysDone: [Int] = []) -> Habit {
        let today = Calendar.current.startOfDay(for: .now)
        let days = daysDone.map { Calendar.current.date(byAdding: .day, value: -$0, to: today)! }
        return Habit(name: name, icon: "figure.run", color: .green, completions: Set(days))
    }

    private func write(_ habits: [Habit], to url: URL) throws {
        let container = try HabitStore.makeContainer(at: url)
        let context = ModelContext(container)
        habits.forEach { context.insert(HabitEntity(from: $0)) }
        try context.save()
    }

    private func read(_ url: URL) async throws -> [Habit] {
        try await SwiftDataHabitRepository(container: HabitStore.makeContainer(at: url)).fetchHabits()
    }

    private var markerExists: Bool {
        FileManager.default.fileExists(atPath: locations.migrationMarker!.path)
    }

    // MARK: - Testler

    @Test("Migration copies habits and completions")
    func copiesHabits() async throws {
        let running = habit("Running", daysDone: [0, 1, 5])
        let reading = habit("Reading", daysDone: [2])
        try write([running, reading], to: locations.legacyStore)

        let url = StoreMigrator().migrateIfNeeded(locations)

        #expect(url == locations.groupStore)
        #expect(markerExists)
        let migrated = try await read(url)
        #expect(Set(migrated.map(\.id)) == [running.id, reading.id])
        #expect(migrated.first { $0.id == running.id }?.completedDays == running.completedDays)
        #expect(migrated.first { $0.id == reading.id }?.completedDays == reading.completedDays)
    }

    @Test("Migration keeps the old store in place and readable")
    func keepsLegacyStore() async throws {
        let habits = [habit("Running", daysDone: [0]), habit("Reading")]
        try write(habits, to: locations.legacyStore)

        _ = StoreMigrator().migrateIfNeeded(locations)

        #expect(FileManager.default.fileExists(atPath: locations.legacyStore.path))
        let legacy = try await read(locations.legacyStore)
        #expect(Set(legacy.map(\.id)) == Set(habits.map(\.id)))
    }

    @Test("Migration merges without duplicates")
    func mergesWithoutDuplicates() async throws {
        let habits = [habit("Running"), habit("Reading"), habit("Water")]
        try write(habits, to: locations.legacyStore)
        // Yarıda kalmış bir deneme: bir kayıt grup store'una geçmiş ama işaret yazılmamış.
        try write([habits[0]], to: locations.groupStore!)

        let url = StoreMigrator().migrateIfNeeded(locations)

        let migrated = try await read(url)
        #expect(migrated.count == 3)
        #expect(Set(migrated.map(\.id)) == Set(habits.map(\.id)))
    }

    @Test("Marker means migration never runs again")
    func markerStopsMigration() throws {
        try write([habit("Running")], to: locations.legacyStore)
        _ = StoreMigrator().migrateIfNeeded(locations)

        var copyCount = 0
        let migrator = StoreMigrator(copyRecords: { _, _ in copyCount += 1 })
        let url = migrator.migrateIfNeeded(locations)

        #expect(url == locations.groupStore)
        #expect(copyCount == 0)
    }

    @Test("No old store writes the marker and uses the group store")
    func noLegacyStore() throws {
        var copyCount = 0
        let migrator = StoreMigrator(copyRecords: { _, _ in copyCount += 1 })

        let url = migrator.migrateIfNeeded(locations)

        #expect(url == locations.groupStore)
        #expect(markerExists)
        #expect(copyCount == 0)
    }

    @Test("Failed migration keeps using the old store and retries next launch")
    func failedMigrationFallsBack() async throws {
        let habits = [habit("Running", daysDone: [0]), habit("Reading")]
        try write(habits, to: locations.legacyStore)

        // Kopyalama yarıda kalıp hata veriyor: bir kayıt yazılmış, sonra hata.
        let failing = StoreMigrator(copyRecords: { _, group in
            try self.write([habits[0]], to: group)
            throw InjectedFailure()
        })
        let firstLaunch = failing.migrateIfNeeded(locations)

        #expect(firstLaunch == locations.legacyStore)
        #expect(markerExists == false)
        #expect(try await read(firstLaunch).count == 2)

        let secondLaunch = StoreMigrator().migrateIfNeeded(locations)

        #expect(secondLaunch == locations.groupStore)
        #expect(markerExists)
        let migrated = try await read(secondLaunch)
        #expect(migrated.count == 2)
        #expect(Set(migrated.map(\.id)) == Set(habits.map(\.id)))
    }

    @Test("Habit deleted after migration does not come back from the old store")
    func deletedHabitStaysDeleted() async throws {
        let running = habit("Running")
        let reading = habit("Reading")
        try write([running, reading], to: locations.legacyStore)
        let url = StoreMigrator().migrateIfNeeded(locations)

        let repository = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        try await repository.deleteHabit(id: reading.id)

        let nextLaunch = StoreMigrator().migrateIfNeeded(locations)

        let habits = try await read(nextLaunch)
        #expect(habits.map(\.id) == [running.id])
    }

    @Test("Empty store created by the widget does not block migration")
    func widgetStoreDoesNotBlockMigration() async throws {
        let running = habit("Running", daysDone: [0])
        try write([running], to: locations.legacyStore)

        // Widget uygulamadan önce açılıp grup store'unu boş olarak oluşturuyor.
        let widgetURL = try #require(HabitStore.storeURL(for: .widget, locations: locations))
        #expect(try await read(widgetURL).isEmpty)
        #expect(FileManager.default.fileExists(atPath: widgetURL.path))

        let url = try #require(HabitStore.storeURL(for: .app, locations: locations))

        #expect(url == locations.groupStore)
        #expect(try await read(url).map(\.id) == [running.id])
    }

    @Test("Widget role never migrates")
    func widgetNeverMigrates() async throws {
        try write([habit("Running")], to: locations.legacyStore)
        var copyCount = 0
        let migrator = StoreMigrator(copyRecords: { _, _ in copyCount += 1 })

        let url = try #require(HabitStore.storeURL(for: .widget, locations: locations, migrator: migrator))

        #expect(url == locations.groupStore)
        #expect(copyCount == 0)
        #expect(markerExists == false)
        #expect(try await read(url).isEmpty)
    }

    @Test("Missing App Group falls back to the old store")
    func missingGroupFallsBack() {
        let noGroup = StoreLocations(legacyStore: locations.legacyStore, groupStore: nil, migrationMarker: nil)

        #expect(StoreMigrator().migrateIfNeeded(noGroup) == locations.legacyStore)
        #expect(HabitStore.storeURL(for: .widget, locations: noGroup) == nil)
    }

    @Test("Repository sees changes written by another container")
    func seesOtherProcessWrites() async throws {
        let url = locations.groupStore!
        let app = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        let widget = SwiftDataHabitRepository(container: try HabitStore.makeContainer(at: url))
        let running = habit("Running")
        try await app.saveHabit(running)
        #expect(try await app.fetchHabits().first?.isCompleted(on: .now) == false)

        // Widget kendi container'ından bugünü işaretliyor.
        try await widget.toggleCompletion(id: running.id, on: .now)

        #expect(try await app.fetchHabits().first?.isCompleted(on: .now) == true)
    }
}
