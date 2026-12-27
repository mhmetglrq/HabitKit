//
//  HabitDetailViewModel.swift
//  HabitKit
//

import Foundation
import Observation

@MainActor
@Observable
final class HabitDetailViewModel {
    private(set) var habit: Habit
    private(set) var today: Date = .now
    /// Alışkanlık silindiğinde (burada ya da başka yerde) ekran kendini kapatır.
    private(set) var isDeleted = false
    private(set) var isDeleting = false
    var errorMessage: String?

    private let repository: HabitRepository
    private let calendar: Calendar
    private var isRefreshing = false

    init(habit: Habit, repository: HabitRepository, calendar: Calendar = .current) {
        self.habit = habit
        self.repository = repository
        self.calendar = calendar
    }

    var currentStreak: Int { habit.currentStreak(today: today, calendar: calendar) }
    var longestStreak: Int { habit.longestStreak(calendar: calendar) }
    var completionRate: Double { habit.completionRate(today: today, calendar: calendar) }

    func isCompleted(on date: Date) -> Bool {
        habit.isCompleted(on: date, calendar: calendar)
    }

    func toggle(on date: Date) async {
        // Gelecek günü işaretlemek anlamsız; grid zaten göstermiyor ama kural burada da dursun.
        guard calendar.startOfDay(for: date) <= calendar.startOfDay(for: .now) else { return }

        // Optimistic: hücre dokunur dokunmaz boyansın, hata olursa sadece bu gün geri alınsın.
        habit.toggleCompletion(on: date, calendar: calendar)
        do {
            try await repository.toggleCompletion(id: habit.id, on: date)
        } catch {
            habit.toggleCompletion(on: date, calendar: calendar)
            errorMessage = error.localizedDescription
        }
    }

    func refresh() async {
        guard !isRefreshing, !isDeleted else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        today = .now
        do {
            // NEDEN tüm liste? Repository'de tekil fetch yok; MVP'de birkaç alışkanlık için
            // ayrı bir metot eklemek gereksiz.
            if let fresh = try await repository.fetchHabits().first(where: { $0.id == habit.id }) {
                habit = fresh
            } else {
                isDeleted = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func delete() async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await repository.deleteHabit(id: habit.id)
            isDeleted = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
