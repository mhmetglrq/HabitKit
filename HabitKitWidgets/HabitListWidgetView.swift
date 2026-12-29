//
//  HabitListWidgetView.swift
//  HabitKitWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

struct HabitListWidgetView: View {
    let entry: HabitEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryRectangular:
            RectangularView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
        case .systemLarge:
            LargeView(entry: entry)
        default:
            MediumView(entry: entry)
        }
    }
}

// MARK: - Orta

private struct MediumView: View {
    let entry: HabitEntry
    @Environment(\.isAccented) private var isAccented

    var body: some View {
        let (shown, overflow) = WidgetRules.visible(entry.habitsForToday, limit: 3)
        if shown.isEmpty {
            EmptyWidgetView()
                .containerBackground(for: .widget) { Color.surface }
        } else {
            // Satırlar arası ince boşluk: aynı renkli komşu satırlar tek bant gibi görünmesin.
            VStack(spacing: isAccented ? 0 : 2) {
                ForEach(Array(shown.enumerated()), id: \.element.id) { index, habit in
                    if isAccented && index > 0 {
                        // Renkli bantlar yokken satırlar ince bir çizgiyle ayrılır.
                        Rectangle().fill(.white.opacity(0.2)).frame(height: 1).padding(.horizontal, 16)
                    }
                    row(habit, isLast: index == shown.count - 1, overflow: overflow)
                        // Duraklatılan satır sönük: bugün yapılacaklardan ayrılsın.
                        .opacity(habit.isPaused(on: entry.date) ? 0.55 : 1)
                        .frame(maxHeight: .infinity)
                        .background(isAccented ? Color.clear : habit.color.field)
                }
            }
            .containerBackground(for: .widget) {
                // Boşluklardan görünen zemin.
                if isAccented { Color.clear } else { Color.surface }
            }
        }
    }

    private func row(_ habit: Habit, isLast: Bool, overflow: Int) -> some View {
        let ink = isAccented ? Color.white : habit.color.ink
        return HStack(spacing: 10) {
            Link(destination: DeepLink.habit(habit.id).url) {
                HStack(spacing: 10) {
                    HabitIcon(name: habit.icon)
                        .font(.body.weight(.semibold))
                        .frame(width: 24)
                    HStack(spacing: 6) {
                        RowTitle(name: habit.name)
                        if isLast && overflow > 0 {
                            // Son satırda ismin yanında: kenarlara ve köşeye yapışmadan okunur dursun.
                            OverflowBadge(count: overflow, foreground: ink, isCapsule: true)
                                .layoutPriority(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    SevenDayDots(habit: habit, today: entry.date, filled: ink, empty: ink.opacity(0.18), spacing: 3)
                        .frame(width: 84)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
            }
            .accessibilityLabel(StreakLabels.accessibility(for: habit, today: entry.date))

            WidgetCheckButton(habit: habit, today: entry.date, size: 32)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, 16)
    }
}

/// Satır başlığı: önce uygulamadaki kart gibi heavy + expanded; sığmazsa aynı kalınlıkta
/// normal genişliğe geçer, o da sığmazsa sondan kısalır.
private struct RowTitle: View {
    let name: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            text(width: .expanded).fixedSize(horizontal: true, vertical: false)
            text(width: .standard)
        }
    }

    private func text(width: Font.Width) -> some View {
        Text(name)
            .font(.system(.subheadline, weight: .heavy).width(width))
            .fontWeight(.heavy)
            .lineLimit(1)
            .truncationMode(.tail)
    }
}

// MARK: - Büyük

private struct LargeView: View {
    let entry: HabitEntry
    @Environment(\.isAccented) private var isAccented

    var body: some View {
        if entry.habits.isEmpty {
            EmptyWidgetView(foreground: .white)
                .containerBackground(for: .widget) { Color.summarySurface }
        } else {
            let kilim = entry.kilim
            let message = KilimWeaver.message(week: kilim, done: entry.completedToday,
                                              expected: entry.expectedToday, today: entry.date)
            let (shown, overflow) = WidgetRules.visible(entry.habitsForToday, limit: 6)
            VStack(alignment: .leading, spacing: 12) {
                // 7 günlük sütunların yerine bu haftanın kilimi; uygulamadaki çizimin aynısı.
                Link(destination: DeepLink.home.url) {
                    HStack(alignment: .top, spacing: 14) {
                        // Kilim kalan yüksekliğin tamamını alır; kareler boyuna uzar, altında boşluk kalmaz.
                        KilimGrid(week: kilim, unwovenOpacity: 0.2, isAccented: isAccented,
                                  accentedUnwovenOpacity: 0.2, fillsFrame: true)
                            .frame(maxHeight: .infinity)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(entry.completedToday) of \(entry.expectedToday)")
                                .font(.system(size: 26, weight: .heavy).width(.expanded))
                                .minimumScaleFactor(0.7)
                                .lineLimit(1)
                                .widgetAccentable()
                            Text("woven")
                                .font(.system(.headline, weight: .heavy).width(.expanded))
                            Spacer(minLength: 6)
                            Text(message)
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.72))
                                .lineLimit(4)
                                .minimumScaleFactor(0.8)
                            Text(entry.date, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.6))
                                .padding(.top, 4)
                        }
                        // NEDEN sabit genişlik? Kilim kalan genişliğin tamamını alsın; metin dar sütunda kırılır.
                        .frame(width: 112, alignment: .leading)
                        .frame(maxHeight: .infinity, alignment: .topLeading)
                    }
                    .foregroundStyle(.white)
                    .frame(maxHeight: .infinity, alignment: .top)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(entry.completedToday) of \(entry.expectedToday) woven today. This week's kilim, \(kilim.pattern.name), \(kilim.wovenCount) of \(KilimWeek.cellCount) squares. \(message)")

                buttons(shown)
                    .frame(height: shown.count > 3 ? 112 : 76)
                    .overlay(alignment: .topTrailing) {
                        if overflow > 0 {
                            OverflowBadge(count: overflow, foreground: .white)
                                .offset(y: -16)
                        }
                    }
            }
            .padding(16)
            .containerBackground(for: .widget) {
                if isAccented { Color.clear } else { Color.summarySurface }
            }
        }
    }

    private func buttons(_ habits: [Habit]) -> some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
        let rows = habits.count > 3 ? 2 : 1
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(habits) { habit in
                HabitToggleTile(habit: habit, today: entry.date)
                    .opacity(habit.isPaused(on: entry.date) ? 0.5 : 1)
                    .frame(height: rows == 2 ? 52 : 76)
            }
        }
    }
}

/// Büyük widget'taki alışkanlık butonu: dokununca bugünü işaretler.
private struct HabitToggleTile: View {
    let habit: Habit
    let today: Date
    @Environment(\.isAccented) private var isAccented

    private var label: some View {
        VStack(spacing: 4) {
            HabitIcon(name: habit.icon)
                .font(.body.weight(.semibold))
            Text(habit.name)
                .font(.caption.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var body: some View {
        let done = habit.isCompleted(on: today)
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        // Yapıldıysa alan rengiyle dolu; yapılmadıysa koyu zeminde renkli çerçeve.
        let tint = isAccented ? Color.white : habit.color.field
        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
            ZStack {
                if done {
                    shape.fill(tint)
                    // NEDEN oyma? Tinted görünümde her renk tek tona dönüyor; mürekkep renkli yazı
                    // dolgunun içinde kaybolurdu. Oyulan yazı her görünümde okunur.
                    label
                        .foregroundStyle(isAccented ? Color.black : habit.color.ink)
                        .blendMode(isAccented ? .destinationOut : .normal)
                } else {
                    shape.strokeBorder(tint.opacity(isAccented ? 0.5 : 1), lineWidth: 2)
                    label.foregroundStyle(tint)
                }
            }
            .compositingGroup()
            // Oymanın çalışması için vurgu katmanı dolgu ve yazıyı birlikte kapsamalı.
            .widgetAccentable(done)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? "\(habit.name), completed" : "Mark \(habit.name) as done")
    }
}

// MARK: - Kilit ekranı, dikdörtgen

private struct RectangularView: View {
    let entry: HabitEntry

    var body: some View {
        let (shown, overflow) = WidgetRules.visible(entry.habitsForToday, limit: 3)
        Group {
            if shown.isEmpty {
                Text("No habits yet")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                VStack(alignment: .leading, spacing: 3) {
                    ForEach(shown) { habit in
                        HStack(spacing: 6) {
                            Text(habit.name)
                                .font(.system(size: 12, weight: .bold))
                                .lineLimit(1)
                                // Ölçekleme yok: üç isim de aynı puntoda kalsın, uzun olan sondan kısalsın.
                                .truncationMode(.tail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            SevenDayDots(habit: habit, today: entry.date, filled: .white,
                                         empty: .white.opacity(accentedEmptyOpacity), spacing: 2)
                                .frame(width: 66)
                        }
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(habit.isPaused(on: entry.date) ? "\(habit.name), paused"
                            : habit.isCompleted(on: entry.date) ? "\(habit.name), done today" : "\(habit.name), not done today")
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if overflow > 0 {
                        OverflowBadge(count: overflow, foreground: .white).offset(x: 4, y: -12)
                    }
                }
            }
        }
        .widgetURL(entry.habits.isEmpty ? DeepLink.newHabit.url : DeepLink.home.url)
    }
}
