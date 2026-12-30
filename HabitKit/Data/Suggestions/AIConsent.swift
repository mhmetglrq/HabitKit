//
//  AIConsent.swift
//  HabitKit
//

import Foundation
import Observation

/// AI önerileri izni. defaults nil ise (testler, preview'lar) sadece bellekte tutulur.
@MainActor
@Observable
final class AIConsent: AIConsentStore {
    static let defaultsKey = "aiSuggestionsAllowed"

    @ObservationIgnored private let defaults: UserDefaults?

    var isAllowed: Bool {
        didSet { defaults?.set(isAllowed, forKey: Self.defaultsKey) }
    }

    init(defaults: UserDefaults?, initial: Bool = false) {
        self.defaults = defaults
        isAllowed = defaults?.bool(forKey: Self.defaultsKey) ?? initial
    }
}
