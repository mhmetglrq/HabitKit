//
//  PausePeriod.swift
//  HabitKit
//

import Foundation

/// Alışkanlığın duraklatıldığı dönem: `start ..< end`.
// NEDEN devam günü hariç? "Resume" yapılan gün aktif sayılsın: kullanıcı o gün yapabilir ve
// yapmazsa o gün seriden sayılır.
nonisolated struct PausePeriod: Hashable, Sendable {
    let start: CalendarDay
    /// Devam edilen gün; nil ise hâlâ duraklatılmış.
    var end: CalendarDay?

    func contains(_ day: CalendarDay) -> Bool {
        day >= start && (end.map { day < $0 } ?? true)
    }
}
