//
//  SuggestionsViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class SuggestionsViewModel {
    enum State: Equatable {
        case idle
        case loading
        case loaded([HabitSuggestion])
        /// Backend mevcut alışkanlıkları eliyor; elinde yeni öneri kalmadıysa boş liste döner.
        case empty
        case failed(HabitSuggestionError)
    }

    private(set) var state: State = .idle
    private(set) var addedIDs: Set<HabitSuggestion.ID> = []
    var limitReached = false
    var errorMessage: String?

    var goal: String = "" {
        didSet {
            // NEDEN burada? TextField'a ne yazılır ya da yapıştırılırsa yapıştırılsın sınır
            // aşılmasın; backend daha uzun hedefi 422 ile reddediyor.
            if goal.count > HabitSuggestionPolicy.goalMaxLength {
                goal = String(goal.prefix(HabitSuggestionPolicy.goalMaxLength))
            }
        }
    }

    private let service: HabitSuggestionService
    private let addHabitUseCase: AddHabitUseCase
    private var task: Task<Void, Never>?

    init(service: HabitSuggestionService, addHabitUseCase: AddHabitUseCase) {
        self.service = service
        self.addHabitUseCase = addHabitUseCase
    }

    var goalLimit: Int { HabitSuggestionPolicy.goalMaxLength }

    var isLoading: Bool { state == .loading }

    var failureMessage: String? {
        guard case .failed(let error) = state else { return nil }
        return switch error {
        case .serviceUnavailable:
            "The AI model couldn't come up with suggestions right now. Please try again in a moment."
        case .invalidRequest:
            "The server rejected this request. Try a shorter or different goal."
        case .timedOut:
            "The AI took longer than 2 minutes to respond."
        case .network:
            "Couldn't reach the suggestion server. Make sure it's running."
        case .invalidResponse:
            "The server sent a response the app couldn't read."
        }
    }

    /// Dönen Task testlerin isteğin bitmesini bekleyebilmesi için.
    @discardableResult
    func fetch() -> Task<Void, Never> {
        task?.cancel()
        state = .loading
        let goal = goal
        let task = Task { await run(goal: goal) }
        self.task = task
        return task
    }

    func cancel() {
        task?.cancel()
        task = nil
        if state == .loading { state = .idle }
    }

    func isAdded(_ suggestion: HabitSuggestion) -> Bool {
        addedIDs.contains(suggestion.id)
    }

    func add(_ suggestion: HabitSuggestion) async {
        guard !isAdded(suggestion) else { return }
        do {
            try await addHabitUseCase.add(suggestion.makeHabit())
            addedIDs.insert(suggestion.id)
        } catch HabitLimitError.limitReached {
            limitReached = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func run(goal: String) async {
        do {
            let suggestions = try await service.suggestions(
                count: HabitSuggestionPolicy.suggestionCount,
                goal: goal
            )
            // İptal edilmiş eski bir istek geç dönerse yeni durumu ezmesin.
            guard !Task.isCancelled else { return }
            addedIDs = []
            state = suggestions.isEmpty ? .empty : .loaded(suggestions)
        } catch is CancellationError {
            // Kullanıcı vazgeçti; cancel() durumu zaten idle'a aldı, hata gösterilmez.
        } catch let error as HabitSuggestionError {
            guard !Task.isCancelled else { return }
            state = .failed(error)
        } catch {
            guard !Task.isCancelled else { return }
            state = .failed(.network)
        }
    }
}
