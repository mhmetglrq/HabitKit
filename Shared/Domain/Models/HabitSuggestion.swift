//
//  HabitSuggestion.swift
//  HabitKit
//

import Foundation

// NEDEN ayrı model? Öneri henüz bir alışkanlık değil: kaydedilmemiş, geçmişi yok ve
// ekranda gösterilecek bir gerekçesi (reason) var. Renk ve ikon Data katmanında
// uygulamanın anlayacağı değerlere çevrilmiş olarak gelir.
nonisolated struct HabitSuggestion: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String
    let details: String
    let icon: String
    let color: HabitColor
    let reason: String

    init(id: UUID = UUID(), name: String, details: String, icon: String, color: HabitColor, reason: String) {
        self.id = id
        self.name = name
        self.details = details
        self.icon = icon
        self.color = color
        self.reason = reason
    }

    func makeHabit() -> Habit {
        Habit(name: name, details: details, icon: icon, color: color)
    }
}
