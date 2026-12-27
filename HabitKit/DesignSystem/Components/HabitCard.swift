//
//  HabitCard.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
import SwiftUI

struct HabitCard: View {
    let habit: Habit
    var today: Date = .now
    let onToggleToday: () -> Void
    
    var body : some View {
        let color = habit.color.color
        
        VStack(alignment: .leading, spacing: 12) {
            header(color: color)
            
            HeatmapGrid(weeks: 20, color: color, intensity: { habit.isCompleted(on: $0) ? 1 : 0 }, today: today)
            
            Label("\(habit.currentStreak(today: today)) day streak", systemImage: "flame.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(
            Color(.secondarySystemGroupedBackground),
            in: .rect(cornerRadius: 20)
        )
    }
    
    private func header(color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: habit.icon)
                .font(.title3)
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.15), in:.rect(cornerRadius: 12))
        
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.headline)
                
                if !habit.details.isEmpty {
                    Text(habit.details)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer()
            
            CheckButton(
                isCompleted: habit.isCompleted(on: today),
                color: color,
                action: onToggleToday
            )
        }
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview {
    @Previewable @State var habit = Habit.previewList[0]
    
    HabitCard(habit: habit) { habit.toggleCompletion(on: .now)}
        .padding()
        .background(Color(.systemGroupedBackground))
}
#endif
