//
//  SingleHabitWidgetView.swift
//  HabitKitWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

struct SingleHabitWidgetView: View {
    let entry: HabitEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryCircular:
            CircularView(entry: entry)
                .containerBackground(for: .widget) { AccessoryWidgetBackground() }
        default:
            SmallHabitView(entry: entry)
        }
    }
}

// MARK: - Küçük

private struct SmallHabitView: View {
    let entry: HabitEntry
    @Environment(\.isAccented) private var isAccented

    var body: some View {
        if let habit = entry.habit {
            let ink = isAccented ? Color.white : habit.color.ink
            VStack(alignment: .leading, spacing: 0) {
                // İsim kendi satırında, butonun altında: hiçbir isim uzunluğunda ya da seri
                // genişliğinde butonla çakışmasın.
                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .top) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text("\(habit.currentStreak(today: entry.date))")
                                .font(.system(size: 34, weight: .heavy).width(.expanded))
                                .minimumScaleFactor(0.5)
                                .lineLimit(1)
                                .widgetAccentable()
                            // Haftalık seride "wk"; duraklatılmışsa "paused".
                            if let unit = StreakLabels.shortUnit(for: habit, today: entry.date) {
                                Text(unit)
                                    .font(.system(size: 13, weight: .heavy).width(.expanded))
                                    .lineLimit(1)
                                    .fixedSize()
                            }
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(StreakLabels.accessibility(for: habit, today: entry.date))
                        Spacer(minLength: 4)
                        WidgetCheckButton(habit: habit, today: entry.date, size: 40)
                    }
                    Text(habit.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .truncationMode(.tail)
                        .padding(.top, 2)
                }
                .foregroundStyle(ink)
                .accessibilityElement(children: .contain)

                Spacer(minLength: 6)

                StaticHabitGrid(
                    weeks: 11,
                    color: ink,
                    isFilled: { habit.isCompleted(on: $0) },
                    today: entry.date,
                    emptyOpacity: isAccented ? accentedEmptyOpacity : 0.2,
                    isPaused: { habit.isPaused(on: $0) }
                )
                .widgetAccentable()
            }
            .padding(14)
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

// MARK: - Kilit ekranı, dairesel

private struct CircularView: View {
    let entry: HabitEntry

    var body: some View {
        if entry.habits.isEmpty {
            Text("–")
                .font(.display(.title2))
                .accessibilityLabel("No habits yet")
                .widgetURL(DeepLink.newHabit.url)
        } else if entry.selectedID != nil, let habit = entry.habit {
            // Alışkanlık seçiliyse onun serisi.
            ZStack {
                // Tasarımdaki dolu daire; sistem arka planı kilit ekranında her zaman görünmüyor.
                Circle().fill(.white.opacity(0.18))
                VStack(spacing: -2) {
                    HStack(alignment: .firstTextBaseline, spacing: 1) {
                        Text("\(habit.currentStreak(today: entry.date))")
                            .font(.system(size: 22, weight: .heavy).width(.expanded))
                            .minimumScaleFactor(0.5)
                            .widgetAccentable()
                        // Dairede yer dar: sadece haftalık birimi; duraklatma isimden sonra değil.
                        if habit.goal.isWeekly {
                            Text("wk").font(.system(size: 9, weight: .heavy))
                        }
                    }
                    Text(habit.name)
                        .font(.system(size: 10, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .padding(.horizontal, 7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(StreakLabels.accessibility(for: habit, today: entry.date))
            .widgetURL(DeepLink.habit(habit.id).url)
        } else {
            // Seçim yoksa bugünün halkası: kaç alışkanlık yapıldı.
            // Duraklatılan ve haftalık hedefi dolmuş alışkanlıklar bugün beklenmiyor.
            let total = max(entry.expectedToday, 1)
            let done = entry.completedToday
            ZStack {
                Circle().stroke(.white.opacity(accentedEmptyOpacity), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: CGFloat(done) / CGFloat(total))
                    .stroke(.white, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .widgetAccentable()
                Text("\(done)/\(entry.expectedToday)")
                    .font(.system(size: 17, weight: .heavy).width(.expanded))
                    .minimumScaleFactor(0.6)
            }
            .padding(4)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(done) of \(entry.expectedToday) done today")
            .widgetURL(DeepLink.home.url)
        }
    }
}
