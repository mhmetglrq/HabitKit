//
//  ArchivedHabitsView.swift
//  HabitKit
//

import SwiftUI

/// Arşivdeki alışkanlıklar: geri alma ve kalıcı silme. Today'den sheet, Ayarlar'dan push.
struct ArchivedHabitsView: View {
    let viewModel: HabitListViewModel
    @State private var deleting: Habit?
    @State private var isShowingPaywall = false

    var body: some View {
        List {
            if viewModel.archivedHabits.isEmpty {
                Text("Archived habits appear here.")
                    .foregroundStyle(Color.secondaryText)
                    .listRowBackground(Color.surface)
            } else {
                Section {
                    ForEach(viewModel.archivedHabits) { habit in
                        row(habit)
                            .listRowBackground(Color.surface)
                    }
                } footer: {
                    Text(viewModel.hasHabitLimit
                         ? "Archived habits keep their history and past kilims. They don't count toward the free plan."
                         : "Archived habits keep their history and past kilims.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Color.appBackground.ignoresSafeArea())
        .tint(.primary)
        .navigationTitle("Archive")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog(
            "Delete \u{201C}\(deleting?.name ?? "")\u{201D}?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            titleVisibility: .visible,
            presenting: deleting
        ) { habit in
            Button("Delete", role: .destructive) {
                Task { await viewModel.delete(habit) }
            }
        } message: { _ in
            Text("This removes the habit and its entire history. Past kilims stay.")
        }
        .fullScreenCover(isPresented: $isShowingPaywall) {
            PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
        }
    }

    private func row(_ habit: Habit) -> some View {
        HStack(spacing: 12) {
            HabitIcon(name: habit.icon)
                .font(.title3)
                .foregroundStyle(habit.color.ink)
                .frame(width: 40, height: 40)
                .background(habit.color.field, in: .rect(cornerRadius: 10))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(habit.name)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                if let day = habit.archivedOn {
                    Text("Archived \(day.date().formatted(.dateTime.month(.abbreviated).day().year()))")
                        .font(.footnote)
                        .foregroundStyle(Color.secondaryText)
                }
            }
            Spacer(minLength: 8)
            Button("Restore") {
                Task {
                    if !(await viewModel.restore(habit)) { isShowingPaywall = true }
                }
            }
            .buttonStyle(.bordered)
            Button("Delete", systemImage: "trash", role: .destructive) { deleting = habit }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .accessibilityLabel("Delete \(habit.name)")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("ArchivedRow")
    }
}
