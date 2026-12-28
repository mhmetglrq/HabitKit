//
//  HabitCardWidget.swift
//  HabitKitWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

/// Uygulamadaki kartın widget hali: tek alışkanlık, geniş grid.
struct HabitCardWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "HabitCard", intent: SelectHabitIntent.self, provider: SingleHabitProvider()) { entry in
            HabitCardWidgetView(entry: entry)
        }
        .configurationDisplayName("Habit Card")
        .description("One habit with its full history.")
        .supportedFamilies([.systemMedium])
        .contentMarginsDisabled()
    }
}

struct HabitCardWidgetView: View {
    let entry: HabitEntry
    @Environment(\.isAccented) private var isAccented

    var body: some View {
        if let habit = entry.habit {
            let ink = isAccented ? Color.white : habit.color.ink
            HabitCardLayout(habit: habit, today: entry.date, spacing: 10, titleLineLimit: 1) {
                WidgetCheckButton(habit: habit, today: entry.date, size: 44)
            } grid: {
                // Hafta sayısı kalan alana göre: grid widget'ın genişliğini doldursun.
                GeometryReader { proxy in
                    StaticHabitGrid(
                        weeks: StaticHabitGrid.weeksToFill(width: proxy.size.width, height: proxy.size.height),
                        color: ink,
                        isFilled: { habit.isCompleted(on: $0) },
                        today: entry.date,
                        emptyOpacity: isAccented ? accentedEmptyOpacity : Metrics.emptyOpacity,
                        isPaused: { habit.isPaused(on: $0) }
                    )
                    .widgetAccentable()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
            .foregroundStyle(ink)
            .padding(16)
            .containerBackground(for: .widget) {
                if isAccented { Color.clear } else { habit.color.field }
            }
            .widgetURL(DeepLink.habit(habit.id).url)
        } else {
            EmptyWidgetView()
                .containerBackground(for: .widget) { Color.surface }
        }
    }
}
