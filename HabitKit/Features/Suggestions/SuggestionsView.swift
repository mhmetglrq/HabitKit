//
//  SuggestionsView.swift
//  HabitKit
//

import SwiftUI

struct SuggestionsView: View {
    @State private var viewModel: SuggestionsViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var isGoalFocused: Bool

    init(viewModel: SuggestionsViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    goalSection
                    stateContent
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AI Suggestions")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $viewModel.limitReached) {
                PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
            }
            .alert("Something went wrong", isPresented: isShowingError) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "")
            }
        }
        // NEDEN? Sheet kapandıktan sonra 2 dakikalık bir istek arka planda boşuna sürmesin.
        .onDisappear { viewModel.cancel() }
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("What would you like to improve?")
                .font(.headline)

            TextField("e.g. sleep better, read more (optional)", text: $viewModel.goal, axis: .vertical)
                .lineLimit(1...4)
                .focused($isGoalFocused)
                .padding(12)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 12))
                .disabled(viewModel.isLoading)

            HStack {
                Spacer()
                Text("\(viewModel.goal.count)/\(viewModel.goalLimit)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(viewModel.goal.count >= viewModel.goalLimit ? .orange : .secondary)
                    .accessibilityLabel("\(viewModel.goal.count) of \(viewModel.goalLimit) characters")
            }

            Button {
                isGoalFocused = false
                viewModel.fetch()
            } label: {
                Label("Get Suggestions", systemImage: "sparkles")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(viewModel.isLoading)
        }
    }

    @ViewBuilder
    private var stateContent: some View {
        switch viewModel.state {
        case .idle:
            Text("Leave the goal empty for general ideas. Habits you already track won't be suggested again.")
                .font(.footnote)
                .foregroundStyle(.secondary)

        case .loading:
            VStack(spacing: 12) {
                ProgressView()
                    .controlSize(.large)
                Text("Thinking…")
                    .font(.headline)
                Text("This can take up to 2 minutes.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Button("Cancel", role: .cancel) { viewModel.cancel() }
                    .buttonStyle(.bordered)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)

        case .loaded(let suggestions):
            ForEach(suggestions) { suggestion in
                SuggestionCard(
                    suggestion: suggestion,
                    isAdded: viewModel.isAdded(suggestion)
                ) {
                    Task { await viewModel.add(suggestion) }
                }
            }

        case .empty:
            ContentUnavailableView {
                Label("No new suggestions", systemImage: "sparkles")
            } description: {
                Text("You may already track everything the AI came up with. Try a different goal.")
            } actions: {
                Button("Try Again") { viewModel.fetch() }
                    .buttonStyle(.bordered)
            }

        case .failed:
            ContentUnavailableView {
                Label("Couldn't get suggestions", systemImage: "exclamationmark.triangle")
            } description: {
                Text(viewModel.failureMessage ?? "")
            } actions: {
                Button("Try Again") { viewModel.fetch() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )
    }
}

private struct SuggestionCard: View {
    let suggestion: HabitSuggestion
    let isAdded: Bool
    let onAdd: () -> Void

    var body: some View {
        let color = suggestion.color.field

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Image(systemName: suggestion.icon)
                    .font(.title3)
                    .foregroundStyle(color)
                    .frame(width: 40, height: 40)
                    .background(color.opacity(0.15), in: .rect(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(suggestion.name)
                        .font(.headline)
                    if !suggestion.details.isEmpty {
                        Text(suggestion.details)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                Button(action: onAdd) {
                    Label(isAdded ? "Added" : "Add", systemImage: isAdded ? "checkmark" : "plus")
                }
                .buttonStyle(.bordered)
                .tint(isAdded ? .green : color)
                .disabled(isAdded)
                .accessibilityLabel(isAdded ? "Added \(suggestion.name)" : "Add \(suggestion.name)")
            }

            if !suggestion.reason.isEmpty {
                Label {
                    Text(suggestion.reason)
                        .font(.callout)
                        .fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "lightbulb.fill")
                        .foregroundStyle(.yellow)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.tertiarySystemGroupedBackground), in: .rect(cornerRadius: 10))
            }
        }
        .padding()
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 20))
        .animation(.snappy, value: isAdded)
    }
}

#if DEBUG
#Preview("Loaded") {
    SuggestionsView(viewModel: AppContainer.preview(habits: []).previewSuggestionsViewModel())
}
#endif
