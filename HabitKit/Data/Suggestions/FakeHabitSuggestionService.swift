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
    var supportMessage: String?
    private(set) var requests: [HabitSuggestionRequest] = []

    init(result: Result<[HabitSuggestion], HabitSuggestionError> = .success(FakeHabitSuggestionService.samples),
         delay: Duration = .zero) {
        self.result = result
        self.delay = delay
    }

    func suggestions(for request: HabitSuggestionRequest) async throws -> HabitSuggestionBatch {
        requests.append(request)
        // Task.sleep iptal edilince CancellationError fırlatır; gerçek servisle aynı davranış.
        try await Task.sleep(for: delay)
        if let supportMessage {
            return HabitSuggestionBatch(suggestions: [], remainingToday: remainingToday, supportMessage: supportMessage)
        }
        return HabitSuggestionBatch(suggestions: try result.get(), remainingToday: remainingToday)
    }

    nonisolated static let sampleSupportMessage = "It sounds like things are heavy right now. You don't have to handle this alone: talking to someone you trust or a local support line can help."

    nonisolated static let samples: [HabitSuggestion] = [
        HabitSuggestion(name: "Evening walk", details: "20 minutes after dinner",
                        icon: "figure.walk", color: .green,
                        reason: "Light movement after meals helps digestion and sleep.",
                        sources: [URL(string: "https://www.cdc.gov/physical-activity-basics/")!]),
        HabitSuggestion(name: "No screens in bed", details: "Phone stays outside the bedroom",
                        icon: "moon.fill", color: .indigo,
                        reason: "Blue light late at night makes it harder to fall asleep."),
        HabitSuggestion(name: "Drink water", details: "A glass after waking up",
                        icon: "drop.fill", color: .blue,
                        reason: "Starting the day hydrated is an easy, keystone win.")
    ]
}
#endif
