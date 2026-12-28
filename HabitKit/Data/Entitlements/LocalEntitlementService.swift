//
//  LocalEntitlementService.swift
//  HabitKit
//

import Foundation
import Observation

// NEDEN @Observable? isPro değiştiğinde (ileride StoreKit satın alması) onu okuyan
// ekranlar, örneğin `+` butonu, kendiliğinden güncellensin.
@Observable
final class LocalEntitlementService: EntitlementService {
    // StoreKit bağlanana kadar herkes ücretsiz planda.
    var isPro: Bool

    init(isPro: Bool = false) {
        self.isPro = isPro
    }
}
