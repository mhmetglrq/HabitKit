//
//  HabitDetailView.swift
//  HabitKit
//

import SwiftUI

struct HabitDetailView: View {
    @State private var viewModel: HabitDetailViewModel
    @State private var isEditing = false
    @State private var isConfirmingDelete = false

    @Environment(ViewModelFactory.self) private var factory
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    init(viewModel: HabitDetailViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        let habit = viewModel.habit
        let color = habit.color.field

        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header(habit: habit, color: color)
                gridCard(color: color)
                stats

                Button("Delete Habit", systemImage: "trash", role: .destructive) {
                    isConfirmingDelete = true
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .disabled(viewModel.isDeleting)
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(habit.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { isEditing = true }
            }
        }
        .confirmationDialog(
            "Delete \u{201C}\(habit.name)\u{201D}?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                Task { await viewModel.delete() }
            }
        } message: {
            Text("This removes the habit and its entire history.")
        }
        .sheet(isPresented: $isEditing, onDismiss: refresh) {
            HabitFormView(viewModel: factory.makeFormViewModel(mode: .edit(viewModel.habit)))
        }
        .onChange(of: viewModel.isDeleted) { _, deleted in
            if deleted { dismiss() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refresh() }
        }
        .task {
            for await _ in NotificationCenter.default.notifications(named: .NSCalendarDayChanged) {
                await viewModel.refresh()
            }
        }
        .alert("Something went wrong", isPresented: isShowingError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private func header(habit: Habit, color: Color) -> some View {
        HStack(spacing: 14) {
            Image(systemName: habit.icon)
                .font(.title)
                .foregroundStyle(color)
                .frame(width: 56, height: 56)
                .background(color.opacity(0.15), in: .rect(cornerRadius: 16))

            VStack(alignment: .leading, spacing: 4) {
                Text(habit.name)
                    .font(.title2.bold())
                if !habit.details.isEmpty {
                    Text(habit.details)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func gridCard(color: Color) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Last 52 weeks")
                .font(.headline)

            // NEDEN 28 pt? Geçmiş bir güne parmakla rahat dokunulabilsin; 52 hafta ekrana
            // sığmadığı için grid yatay kayıyor ve açılışta bugünden başlıyor.
            HeatmapGrid(
                weeks: 52,
                color: color,
                intensity: { viewModel.isCompleted(on: $0) ? 1 : 0 },
                cellSize: 28,
                spacing: 4,
                onTap: { date in Task { await viewModel.toggle(on: date) } },
                today: viewModel.today
            )

            Text("Tap a day to mark it as done or undo it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
    }

    private var stats: some View {
        // NEDEN fixedSize + maxHeight? Bir başlık iki satıra kayınca kutular farklı boyda
        // ve kaymış görünmesin; hepsi en uzun olanın boyunu alsın.
        HStack(alignment: .top, spacing: 12) {
            StatTile(title: "Current streak", value: "\(viewModel.currentStreak)", systemImage: "flame.fill")
            StatTile(title: "Longest streak", value: "\(viewModel.longestStreak)", systemImage: "trophy.fill")
            StatTile(
                title: "Completion",
                value: viewModel.completionRate.formatted(.percent.precision(.fractionLength(0))),
                systemImage: "chart.pie.fill"
            )
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }

    private func refresh() {
        Task { await viewModel.refresh() }
    }
}

private struct StatTile: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 16))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview {
    let container = AppContainer.preview()
    NavigationStack {
        HabitDetailView(
            viewModel: container.viewModelFactory.makeDetailViewModel(habit: .previewList[1])
        )
    }
    .environment(container.viewModelFactory)
}
#endif
