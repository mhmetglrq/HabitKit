//
//  OnboardingViewModel.swift
//  HabitKit
//

import Foundation
import Observation

/// İlk açılışın gösterilip gösterilmediği.
@MainActor
protocol OnboardingStore: AnyObject {
    var isCompleted: Bool { get set }
}

final class UserDefaultsOnboardingStore: OnboardingStore {
    private let defaults: UserDefaults
    private let key = "onboardingCompleted"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var isCompleted: Bool {
        get { defaults.bool(forKey: key) }
        set { defaults.set(newValue, forKey: key) }
    }
}

/// Bellek içi; testler ve UI testleri için.
final class InMemoryOnboardingStore: OnboardingStore {
    var isCompleted: Bool

    init(isCompleted: Bool) {
        self.isCompleted = isCompleted
    }
}

/// Hazır alışkanlık.
nonisolated struct HabitPreset: Identifiable, Hashable, Sendable {
    let name: String
    let icon: String
    let color: HabitColor
    var id: String { name }

    // Renkler öneri sırasıyla: ilk seçilen üçü birbirinden ayrılsın.
    static let all: [HabitPreset] = [
        HabitPreset(name: "Walk", icon: "figure.walk", color: .green),
        HabitPreset(name: "Read", icon: "book.fill", color: .blue),
        HabitPreset(name: "Drink water", icon: "drop.fill", color: .purple),
        HabitPreset(name: "Stretch", icon: "figure.yoga", color: .orange),
        HabitPreset(name: "Meditate", icon: "leaf.fill", color: .mint),
        HabitPreset(name: "Journal", icon: "pencil", color: .pink),
    ]
}

@MainActor
@Observable
final class OnboardingViewModel {
    private(set) var selected: [HabitPreset] = []
    private(set) var isSaving = false
    var errorMessage: String?

    @ObservationIgnored private let store: OnboardingStore
    @ObservationIgnored private let addHabitUseCase: AddHabitUseCase

    init(store: OnboardingStore, addHabitUseCase: AddHabitUseCase) {
        self.store = store
        self.addHabitUseCase = addHabitUseCase
    }

    /// Sınır varsa (Pro açık, ücretsiz plan) en fazla limit kadar seçilebilir.
    var selectionLimit: Int {
        addHabitUseCase.canAdd(currentCount: HabitPreset.all.count) ? HabitPreset.all.count : AddHabitUseCase.freeHabitLimit
    }

    func isSelected(_ preset: HabitPreset) -> Bool { selected.contains(preset) }

    func canSelect(_ preset: HabitPreset) -> Bool { isSelected(preset) || selected.count < selectionLimit }

    func toggle(_ preset: HabitPreset) {
        if let index = selected.firstIndex(of: preset) {
            selected.remove(at: index)
        } else if selected.count < selectionLimit {
            selected.append(preset)
        }
    }

    /// Seçilenleri seçim sırasıyla ekler. Bittiyse true.
    func finish() async -> Bool {
        guard !isSaving else { return false }
        isSaving = true
        defer { isSaving = false }
        do {
            for preset in selected {
                try await addHabitUseCase.add(Habit(name: preset.name, icon: preset.icon, color: preset.color))
            }
            store.isCompleted = true
            return true
        } catch HabitLimitError.limitReached {
            // Seçim limitle sınırlı; yine de olursa eklenenlerle devam edilir.
            store.isCompleted = true
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func skip() {
        store.isCompleted = true
    }
}
