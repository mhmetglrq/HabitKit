//
//  LifeGridCard.swift
//  HabitKit
//

import SwiftUI

// Tüm alışkanlıkların günlük ortalaması: her hücre o gün yapılanların oranı kadar dolu.
struct LifeGridCard: View {
    let todayProgress: Double
    let today: Date
    let intensity: (Date) -> Double

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Life Grid")
                        .font(.headline)
                    Text("All habits, last 52 weeks")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Gauge(value: todayProgress) {
                    Text("Today")
                } currentValueLabel: {
                    Text(todayProgress, format: .percent.precision(.fractionLength(0)))
                }
                .gaugeStyle(.accessoryCircularCapacity)
                .tint(.indigo)
                .accessibilityLabel("Today's progress")
            }

            HeatmapGrid(
                weeks: 52,
                color: .indigo,
                intensity: intensity,
                cellSize: 10,
                today: today
            )
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }
}

#Preview {
    LifeGridCard(todayProgress: 0.67, today: .now, intensity: { _ in .random(in: 0...1) })
        .padding()
        .background(Color(.systemGroupedBackground))
}
