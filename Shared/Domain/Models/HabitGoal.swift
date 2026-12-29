//
//  HabitGoal.swift
//  HabitKit
//

import Foundation

/// Alışkanlığın hedefi: her gün ya da haftada belirli sayıda gün.
nonisolated enum HabitGoal: Hashable, Sendable {
    case everyDay
    case timesPerWeek(Int)

    static let weeklyRange = 1...6

    /// Saklanan değerden; 7 ve aralık dışı değerler "her gün".
    init(weeklyTarget: Int) {
        self = Self.weeklyRange.contains(weeklyTarget) ? .timesPerWeek(weeklyTarget) : .everyDay
    }

    /// Haftada kaç gün; her gün için 7.
    var weeklyTarget: Int {
        if case .timesPerWeek(let count) = self { count } else { 7 }
    }

    var isWeekly: Bool {
        if case .timesPerWeek = self { true } else { false }
    }
}
