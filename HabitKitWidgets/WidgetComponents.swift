//
//  WidgetComponents.swift
//  HabitKitWidgets
//

import AppIntents
import SwiftUI
import WidgetKit

extension EnvironmentValues {
    /// Tinted ya da clear görünüm: renkler kaybolur, sadece opaklık farkı kalır.
    var isAccented: Bool { widgetRenderingMode != .fullColor }
}

/// Tinted görünümde dolu/boş ayrımı; boş öğeler bu opaklıkta çizilir.
let accentedEmptyOpacity = 0.25

/// Uygulamayı açmadan bugünü işaretleyen kontrol butonu.
struct WidgetCheckButton: View {
    let habit: Habit
    let today: Date
    var size: CGFloat = 44
    var ink: Color? = nil
    var field: Color? = nil

    @Environment(\.isAccented) private var isAccented

    var body: some View {
        let done = habit.isCompleted(on: today)
        Button(intent: ToggleHabitIntent(habitID: habit.id)) {
            CheckBox(
                isCompleted: done,
                ink: isAccented ? .white : (ink ?? habit.color.ink),
                field: field ?? habit.color.field,
                size: size,
                isAccented: isAccented
            )
            .widgetAccentable()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(done ? "\(habit.name), completed" : "Mark \(habit.name) as done")
    }
}

/// Son 7 günün noktaları; en sağda bugün.
struct SevenDayDots: View {
    let habit: Habit
    let today: Date
    let filled: Color
    var empty: Color? = nil
    var spacing: CGFloat = 4
    var cornerRatio: CGFloat = 0.32

    @Environment(\.isAccented) private var isAccented

    var body: some View {
        HStack(spacing: spacing) {
            ForEach(WidgetRules.lastDays(7, today: today), id: \.self) { day in
                let done = habit.isCompleted(on: day)
                GeometryReader { proxy in
                    let shape = RoundedRectangle(cornerRadius: proxy.size.width * cornerRatio, style: .continuous)
                    if done {
                        shape.fill(isAccented ? .white : filled).widgetAccentable()
                    } else if habit.isPaused(on: day) {
                        // Grid'deki gibi: duraklatılmış gün içi boş çerçeve.
                        shape.strokeBorder((isAccented ? Color.white : filled).opacity(0.6), lineWidth: max(1, proxy.size.width * 0.16))
                    } else {
                        shape.fill(isAccented ? Color.white.opacity(accentedEmptyOpacity) : (empty ?? filled.opacity(Metrics.emptyOpacity)))
                    }
                }
                .aspectRatio(1, contentMode: .fit)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Hiç alışkanlık yokken; dokununca uygulamada form açılır.
struct EmptyWidgetView: View {
    var foreground: Color = .primary

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "plus")
                .font(.title2.weight(.bold))
                .widgetAccentable()
            Spacer(minLength: 0)
            Text("No habits yet")
                .font(.display(.headline))
            Text("Tap to add one")
                .font(.subheadline.weight(.medium))
                .opacity(0.7)
        }
        .foregroundStyle(foreground)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(16)
        .widgetURL(DeepLink.newHabit.url)
    }
}

/// "+N": sığmayan alışkanlık sayısı.
struct OverflowBadge: View {
    let count: Int
    var foreground: Color = .primary
    /// Renkli zeminde ayrışsın diye hafif dolgulu kapsül içinde.
    var isCapsule = false

    var body: some View {
        Text("+\(count)")
            .font(.footnote.weight(.heavy))
            .foregroundStyle(foreground)
            .padding(.horizontal, isCapsule ? 7 : 0)
            .padding(.vertical, isCapsule ? 2 : 0)
            .background {
                if isCapsule { Capsule().fill(foreground.opacity(0.14)) }
            }
            .fixedSize()
            .accessibilityLabel("\(count) more habits")
    }
}
