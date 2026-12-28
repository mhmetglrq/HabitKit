//
//  HabitSuggestionService.swift
//  HabitKit
//

import Foundation

nonisolated enum HabitSuggestionError: Error, Equatable, Sendable {
    /// Sunucu çalışıyor ama LLM cevap üretemedi (HTTP 503).
    case serviceUnavailable
    /// Sunucu isteği reddetti (HTTP 422), örneğin çok uzun bir hedef.
    case invalidRequest
    case timedOut
    case invalidResponse
    case network
}

nonisolated enum HabitSuggestionPolicy {
    static let suggestionCount = 3
    // Backend daha uzun hedefleri 422 ile reddediyor; istemci aynı sınırı uygular.
    static let goalMaxLength = 300
}

@MainActor
protocol HabitSuggestionService {
    func suggestions(count: Int, goal: String?) async throws -> [HabitSuggestion]
}
