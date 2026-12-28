//
//  HabitCard.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import SwiftUI

struct HabitCard: View {
    let habit: Habit
    var today: Date = .now
    let onToggleToday: () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let field = habit.color.field
        let ink = habit.color.ink

        VStack(alignment: .leading, spacing: 16) {
            if dynamicTypeSize.isAccessibilitySize {
                // En büyük boyutlarda isim yan yana sıkışınca harf harf kırpılıyordu;
                // ikon ve buton üst satıra çıkıyor, isim tam genişliği alıyor.
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .center) {
                        icon
                        Spacer()
                        checkButton(ink: ink, field: field)
                    }
                    titles
                }
            } else {
                HStack(alignment: .top, spacing: 14) {
                    icon.padding(.top, 4)
                    titles.frame(maxWidth: .infinity, alignment: .leading)
                    checkButton(ink: ink, field: field)
                }
            }

            StaticHabitGrid(weeks: 26, color: ink, isFilled: { habit.isCompleted(on: $0) }, today: today)
        }
        .foregroundStyle(ink)
        .padding(16)
        .background(field, in: .rect(cornerRadius: Radius.card, style: .continuous))
    }

    private var icon: some View {
        HabitIcon(name: habit.icon)
            .font(.title2)
            .frame(minWidth: 32)
            .accessibilityHidden(true)
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(habit.name)
                .font(.display(.title3))
                .fixedSize(horizontal: false, vertical: true)
            Text(streakText)
                .font(.subheadline.weight(.medium))
        }
    }

    private func checkButton(ink: Color, field: Color) -> some View {
        CheckButton(
            isCompleted: habit.isCompleted(on: today),
            ink: ink,
            field: field,
            action: onToggleToday
        )
    }

    private var streakText: String {
        let streak = habit.currentStreak(today: today)
        return streak == 0 ? "No streak yet" : "\(streak)-day streak"
    }
}

#if DEBUG
#Preview {
    @Previewable @State var habit = Habit.previewList[0]

    HabitCard(habit: habit) { habit.toggleCompletion(on: .now) }
        .padding()
        .background(Color.appBackground)
}
#endif
