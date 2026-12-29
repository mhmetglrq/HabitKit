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

    var body: some View {
        let field = habit.color.field
        let ink = habit.color.ink

        HabitCardLayout(habit: habit, today: today) {
            CheckButton(
                isCompleted: habit.isCompleted(on: today),
                ink: ink,
                field: field,
                action: onToggleToday
            )
        } grid: {
            StaticHabitGrid(weeks: 26, color: ink, isFilled: { habit.isCompleted(on: $0) }, today: today,
                            isPaused: { habit.isPaused(on: $0) })
        }
        .foregroundStyle(ink)
        .padding(16)
        .background(field, in: .rect(cornerRadius: Radius.card, style: .continuous))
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
