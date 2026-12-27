//
//  HabitFormViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitFormViewModel {
    enum Mode {
        case create
        case edit(Habit)
    }

    var name: String
    var details: String
    var icon: String
    var color: HabitColor

    private(set) var isSaving = false
    private(set) var limitReached = false
    var errorMessage: String?

    let mode: Mode
    private let repository: HabitRepository
    private let addHabitUseCase: AddHabitUseCase

    init(mode: Mode, repository: HabitRepository, addHabitUseCase: AddHabitUseCase) {
        self.mode = mode
        self.repository = repository
        self.addHabitUseCase = addHabitUseCase

        switch mode {
        case .create:
            name = ""
            details = ""
            icon = "star.fill"
            color = .blue
        case .edit(let habit):
            name = habit.name
            details = habit.details
            icon = habit.icon
            color = habit.color
        }
    }

    var isEditing: Bool {
        if case .edit = mode { true } else { false }
    }

    var title: String {
        isEditing ? "Edit Habit" : "New Habit"
    }

    var canSave: Bool {
        !trimmedName.isEmpty && !isSaving
    }

    /// Formun üstündeki canlı önizleme ve kaydedilecek değer aynı kaynaktan gelsin diye.
    var draft: Habit {
        switch mode {
        case .create:
            return Habit(name: trimmedName, details: trimmedDetails, icon: icon, color: color)
        case .edit(let original):
            // NEDEN orijinalden kopyalıyoruz? id, createdAt ve geçmiş tamamlamalar
            // düzenlemede korunmalı; sadece formdaki alanlar değişir.
            var habit = original
            habit.name = trimmedName
            habit.details = trimmedDetails
            habit.icon = icon
            habit.color = color
            return habit
        }
    }

    /// Başarılıysa true döner; çağıran ekranı kapatır.
    func save() async -> Bool {
        guard canSave else { return false }
        isSaving = true
        defer { isSaving = false }

        do {
            if isEditing {
                try await repository.saveHabit(draft)
            } else {
                try await addHabitUseCase.add(draft)
            }
            return true
        } catch HabitLimitError.limitReached {
            limitReached = true
            errorMessage = "The free plan includes up to \(AddHabitUseCase.freeHabitLimit) habits."
            return false
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedDetails: String {
        details.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
