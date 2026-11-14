//
//  HabitEntity.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import Foundation
import SwiftData


@Model
final class HabitEntity{
    
    var id: UUID = UUID()
    var name: String = ""
    var details: String = ""
    var icon: String = "star.fill"
    var colorRaw: String = "blue"
    var createdAt: Date = Date.now
    var completionDates: [Date] = []

    init(id: UUID, name: String, details: String, icon: String, colorRaw: String, createdAt: Date, completions: [Date]) {
        self.id = id
        self.name = name
        self.details = details
        self.icon = icon
        self.colorRaw = colorRaw
        self.createdAt = createdAt
        self.completionDates = completions
    }
}
