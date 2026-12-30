//
//  FakeHabitSuggestionService.swift
//  HabitKit
//

import Foundation

#if DEBUG
// Preview'lar, unit testler ve UI testleri için; backend gerektirmez.
final class FakeHabitSuggestionService: HabitSuggestionService {
    var result: Result<[HabitSuggestion], HabitSuggestionError>
    var delay: Duration
    var remainingToday: Int?
    private(set) var requests: [(count: Int, goal: String?)] = []

    init(result: Result<[HabitSuggestion], HabitSuggestionError> = .success(FakeHabitSuggestionService.samples),
         delay: Duration = .zero) {
        self.result = result
        self.delay = delay
    }

    func suggestions(count: Int, goal: String?) async throws -> HabitSuggestionBatch {
        requests.append((count, goal))
        // Task.sleep iptal edilince CancellationError fırlatır; gerçek servisle aynı davranış.
        try await Task.sleep(for: delay)
        return HabitSuggestionBatch(suggestions: try result.get(), remainingToday: remainingToday)
    }

    nonisolated static let samples: [HabitSuggestion] = [
        HabitSuggestion(name: "Evening walk", details: "20 minutes after dinner",
                        icon: "figure.walk", color: .green,
                        reason: "Light movement after meals helps digestion and sleep."),
        HabitSuggestion(name: "No screens in bed", details: "Phone stays outside the bedroom",
                        icon: "moon.fill", color: .indigo,
                        reason: "Blue light late at night makes it harder to fall asleep."),
        HabitSuggestion(name: "Drink water", details: "A glass after waking up",
                        icon: "drop.fill", color: .blue,
                        reason: "Starting the day hydrated is an easy, keystone win.")
    ]
}
#endif
