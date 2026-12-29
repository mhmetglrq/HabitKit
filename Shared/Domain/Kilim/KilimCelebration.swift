//
//  KilimCelebration.swift
//  HabitKit
//

import Foundation

/// Kullanıcının dokunuşuyla bir satırın ya da bütün haftanın tamamlandığı an.
nonisolated struct KilimCelebration: Equatable, Identifiable, Sendable {
    enum Kind: Sendable { case row, week }
    let id = UUID()
    let kind: Kind
    let row: Int
}
