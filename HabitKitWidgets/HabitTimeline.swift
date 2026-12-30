//
//  HabitTimeline.swift
//  HabitKitWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

struct HabitEntry: TimelineEntry {
    let date: Date
    /// Arşivdekiler dahil, uygulamadaki sırayla; kilim bunlardan hesaplanır.
    let allHabits: [Habit]
    /// Kullanıcının widget'a seçtiği alışkanlık; seçilmemişse nil.
    var selectedID: UUID?

    init(date: Date, habits: [Habit], selectedID: UUID? = nil) {
        self.date = date
        self.allHabits = habits
        self.selectedID = selectedID
    }

    /// Gösterilen alışkanlıklar: arşivdekiler yok.
    var habits: [Habit] { allHabits.filter { !$0.isArchived } }

    /// Seçili alışkanlık; silinmişse ya da seçim yoksa ilk alışkanlık.
    var habit: Habit? { WidgetRules.habit(in: habits, selectedID: selectedID) }

    var completedToday: Int { habits.filter { $0.isCompleted(on: date) }.count }
    /// Bugün beklenen alışkanlıklar (yapılanlar dahil); "x of y" ve halkanın paydası.
    var expectedToday: Int { habits.filter { $0.isExpected(on: date, today: date) }.count }
    /// Today widget'ının sırası: duraklatılanlar sonda.
    var habitsForToday: [Habit] { WidgetRules.todayOrder(habits, today: date) }

    /// Bu haftanın kilimi; uygulamadaki kartla aynı kural, canlı hesaplanır.
    var kilim: KilimWeek {
        let calendar = Calendar.current
        let today = CalendarDay(date, timeZone: calendar.timeZone)
        return KilimWeaver.week(
            starting: KilimWeaver.weekStart(containing: today, firstWeekday: calendar.firstWeekday),
            habits: allHabits, today: today, firstWeekday: calendar.firstWeekday, timeZone: calendar.timeZone
        )
    }

    static let placeholder = HabitEntry(date: .now, habits: WidgetPreviewData.habits)
}

private func makeTimeline(_ make: (Date) -> HabitEntry) -> Timeline<HabitEntry> {
    Timeline(entries: WidgetRules.entryDates(now: WidgetClock.now).map(make), policy: .atEnd)
}

/// Widget'ın "şimdi"si.
enum WidgetClock {
    static var now: Date {
        #if DEBUG
        // Ekran görüntüleri için: App Group'taki "debug-today" dosyasında yyyy-MM-dd varsa o günün
        // şu anki saati. Release'te yok; dosya yoksa gerçek zaman.
        if let url = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: HabitStore.appGroupIdentifier)?
            .appending(path: "Library/Application Support/debug-today"),
           let text = try? String(contentsOf: url, encoding: .utf8),
           let day = CalendarDay(string: text.trimmingCharacters(in: .whitespacesAndNewlines)) {
            return day.date().addingTimeInterval(Date.now.timeIntervalSince(Calendar.current.startOfDay(for: .now)))
        }
        #endif
        return .now
    }
}

/// Küçük ve dairesel widget: kullanıcı alışkanlık seçebilir.
struct SingleHabitProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> HabitEntry { .placeholder }

    func snapshot(for configuration: SelectHabitIntent, in context: Context) async -> HabitEntry {
        let habits = await WidgetData.habits()
        // Galerideki önizleme boş kalmasın.
        if context.isPreview && habits.isEmpty { return .placeholder }
        return HabitEntry(date: WidgetClock.now, habits: habits, selectedID: configuration.habit?.id)
    }

    func timeline(for configuration: SelectHabitIntent, in context: Context) async -> Timeline<HabitEntry> {
        let habits = await WidgetData.habits()
        return makeTimeline { HabitEntry(date: $0, habits: habits, selectedID: configuration.habit?.id) }
    }
}

/// Orta, büyük ve dikdörtgen widget: bütün alışkanlıklar.
struct HabitListProvider: TimelineProvider {
    func placeholder(in context: Context) -> HabitEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (HabitEntry) -> Void) {
        Task {
            let habits = await WidgetData.habits()
            completion(context.isPreview && habits.isEmpty ? .placeholder : HabitEntry(date: WidgetClock.now, habits: habits))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HabitEntry>) -> Void) {
        Task {
            let habits = await WidgetData.habits()
            completion(makeTimeline { HabitEntry(date: $0, habits: habits) })
        }
    }
}

struct SingleHabitWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "SingleHabit", intent: SelectHabitIntent.self, provider: SingleHabitProvider()) { entry in
            SingleHabitWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit")
        .description("One habit with its streak.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
        // Küçük widget kendi kenarlarını çiziyor; dairesel widget'ta sistem kenarı kalıyor.
        .contentMarginsDisabled()
    }
}

struct HabitListWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HabitList", provider: HabitListProvider()) { entry in
            HabitListWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("All your habits for today.")
        .supportedFamilies([.systemMedium, .systemLarge, .accessoryRectangular])
        .contentMarginsDisabled()
    }
}

enum WidgetPreviewData {
    static let habits: [Habit] = {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        func days(_ offsets: [Int]) -> Set<Date> {
            Set(offsets.map { calendar.date(byAdding: .day, value: -$0, to: today)! })
        }
        return [
            Habit(name: "Running", icon: "figure.run", color: .green, completions: days(Array(0..<13) + [15, 16, 20, 22, 23, 30, 31, 33, 40, 41, 44, 50, 52, 60, 61, 63, 70])),
            Habit(name: "Reading", icon: "book.fill", color: .orange, completions: days([0, 1, 2, 3, 4, 5, 8, 9, 12, 14, 20])),
            Habit(name: "Water", icon: "drop.fill", color: .blue, completions: days([2, 3, 6, 9, 11, 17, 25, 26, 40])),
        ]
    }()
}
