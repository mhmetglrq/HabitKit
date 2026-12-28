//
//  FakeEntitlementService.swift
//  HabitKitTests
//

import Foundation
@testable import HabitKit

@MainActor
final class FakeEntitlementService: EntitlementService {
    var isPro: Bool

    init(isPro: Bool = false) {
        self.isPro = isPro
    }
}
