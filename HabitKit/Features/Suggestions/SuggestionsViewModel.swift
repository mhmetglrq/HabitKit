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
        /// Sunucu öneri yerine destek mesajı gönderdi.
        case support(String)
        case failed(HabitSuggestionError)
    }

    private(set) var state: State = .idle
    private(set) var addedIDs: Set<HabitSuggestion.ID> = []
    /// Sunucunun bildirdiği bugünkü kalan hak; bildirmediyse nil.
    private(set) var remainingToday: Int?
    var limitReached = false
    var errorMessage: String?

    var goal: String = "" {
        didSet {
            // NEDEN burada? TextField'a ne yazılır ya da yapıştırılırsa yapıştırılsın sınır
            // aşılmasın; backend daha uzun hedefi 422 ile reddediyor.
            if goal.unicodeScalarCount > HabitSuggestionPolicy.goalMaxLength {
                goal = goal.prefix(unicodeScalars: HabitSuggestionPolicy.goalMaxLength)
            }
        }
    }

    private let service: HabitSuggestionService
    private let addHabitUseCase: AddHabitUseCase
    private let consent: AIConsentStore
    private let loadHabits: () async throws -> [Habit]
    private let now: () -> Date
    private let language: String
    private var task: Task<Void, Never>?

    init(service: HabitSuggestionService, addHabitUseCase: AddHabitUseCase, consent: AIConsentStore,
         loadHabits: @escaping () async throws -> [Habit] = { [] }, now: @escaping () -> Date = { .now },
         language: String = RemoteHabitSuggestionService.appLanguage()) {
        self.service = service
        self.addHabitUseCase = addHabitUseCase
        self.consent = consent
        self.loadHabits = loadHabits
        self.now = now
        self.language = language
    }

    /// İzin verilmediyse öneri ekranı yerine izin ekranı gösterilir.
    var needsConsent: Bool { !consent.isAllowed }

    func allowAI() {
        consent.isAllowed = true
    }

    var goalLimit: Int { HabitSuggestionPolicy.goalMaxLength }

    /// Sayaçta gösterilen uzunluk; sunucunun saydığı gibi.
    var goalLength: Int { goal.unicodeScalarCount }

    var isLoading: Bool { state == .loading }

    /// "3 AI suggestions left today". Başlık gelmediyse nil.
    var remainingText: String? {
        guard let remainingToday else { return nil }
        return remainingToday == 1 ? "1 AI suggestion left today" : "\(remainingToday) AI suggestions left today"
    }

    /// Bugünün hakkı bitti: genel hata yerine kendi mesajı.
    var isDailyLimitReached: Bool { state == .failed(.dailyLimitReached) }

    var failureMessage: String? {
        guard case .failed(let error) = state else { return nil }
        return switch error {
        case .serviceUnavailable:
            "The AI model couldn't come up with suggestions right now. Please try again in a moment."
        case .invalidRequest:
            "The server rejected this request. Try a shorter or different goal."
        case .timedOut:
            "This is taking longer than usual. Please try again in a moment."
        case .network:
            "Couldn't connect. Check your internet connection and try again."
        case .invalidResponse:
            "The server sent a response the app couldn't read."
        case .dailyLimitReached:
            "You've used today's AI suggestions. Try again tomorrow."
        case .consentRequired:
            "AI suggestions are turned off."
        }
    }

    /// Dönen Task testlerin isteğin bitmesini bekleyebilmesi için.
    @discardableResult
    func fetch() -> Task<Void, Never> {
        task?.cancel()
        // İzin yoksa istek hazırlanmaz bile; ekran izin sorusunu gösterir.
        guard consent.isAllowed else {
            state = .idle
            return Task {}
        }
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
            // Alışkanlıklar okunamazsa öneri yine istenir, sadece onlarsız.
            let habits = (try? await loadHabits()) ?? []
            let request = HabitSuggestionRequest(
                count: HabitSuggestionPolicy.suggestionCount,
                goal: goal,
                language: language,
                habits: HabitActivity.summaries(of: habits, today: now())
            )
            let batch = try await service.suggestions(for: request)
            // İptal edilmiş eski bir istek geç dönerse yeni durumu ezmesin.
            guard !Task.isCancelled else { return }
            let suggestions = batch.suggestions
            remainingToday = batch.remainingToday
            addedIDs = []
            if let support = batch.supportMessage {
                state = .support(support)
            } else {
                state = suggestions.isEmpty ? .empty : .loaded(suggestions)
            }
        } catch is CancellationError {
            // Kullanıcı vazgeçti; cancel() durumu zaten idle'a aldı, hata gösterilmez.
        } catch let error as HabitSuggestionError {
            guard !Task.isCancelled else { return }
            if error == .dailyLimitReached { remainingToday = 0 }
            // İzin bu arada geri alındıysa hata değil; ekran izin sorusuna döner.
            state = error == .consentRequired ? .idle : .failed(error)
        } catch {
            guard !Task.isCancelled else { return }
            state = .failed(.network)
        }
    }
}
