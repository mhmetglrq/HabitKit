//
//  Habit+Preview.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation

#if DEBUG

nonisolated extension Habit {
    static func sample(
        _ name: String,
        icon: String,
        color: HabitColor,
        density: Double,
        details: String = ""
    ) -> Habit {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        
        let days = (1..<140).compactMap{ offset -> Date? in
            Double.random(in: 0...1) < density
                ? calendar.date(byAdding: .day, value: -offset ,to: today)
                : nil
        }
        
        return Habit(
            name: name,
            details: details,
            icon: icon,
            color: color,
            createdAt: calendar.date(byAdding: .day, value: -140, to: today)!,
            completions: Set(days)
        )
    }
    
    static let previewList: [Habit] = [
        .sample("Running", icon: "figure.run", color: .green, density: 0.6, details: "5 km"),
        .sample("Reading", icon: "book.fill", color: .orange, density: 0.85, details: "20 pages"),
        .sample("Water", icon: "drop.fill", color: .blue, density: 0.4)
    ]
}
#endif
