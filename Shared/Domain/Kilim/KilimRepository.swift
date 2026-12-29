//
//  KilimRepository.swift
//  HabitKit
//

import Foundation

/// Biten haftaların saklanan kilimleri.
@MainActor
protocol KilimRepository {
    /// Saklanan bütün haftalar, sırası belirsiz.
    func fetchWeeks() async throws -> [KilimWeek]

    /// Haftaları ekler; aynı başlangıç günlü hafta varsa onu değiştirir.
    func saveWeeks(_ weeks: [KilimWeek]) async throws
}
