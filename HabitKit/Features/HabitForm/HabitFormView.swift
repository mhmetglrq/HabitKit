//
//  HabitFormView.swift
//  HabitKit
//

import SwiftUI

struct HabitFormView: View {
    @State private var viewModel: HabitFormViewModel
    @State private var isShowingPaywall = false
    @Environment(\.dismiss) private var dismiss

    init(viewModel: HabitFormViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                }

                Section("Details") {
                    TextField("Name", text: $viewModel.name)
                        .textInputAutocapitalization(.sentences)
                    TextField("Description (optional)", text: $viewModel.details, axis: .vertical)
                        .lineLimit(1...3)
                }

                Section("Icon") {
                    iconGrid
                }

                Section("Color") {
                    colorGrid
                }

                if let message = viewModel.errorMessage {
                    Section {
                        Label(message, systemImage: "exclamationmark.circle")
                            .foregroundStyle(.red)
                    }
                }
            }
            .navigationTitle(viewModel.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Task {
                            if await viewModel.save() { dismiss() }
                        }
                    }
                    .disabled(!viewModel.canSave)
                }
            }
            // Liste eski olabilir (ör. başka bir yerden eklenmiş alışkanlık); limit
            // kaydetme anında aşılırsa da kullanıcı sebebini paywall'da görsün.
            .onChange(of: viewModel.limitReached) { _, reached in
                if reached { isShowingPaywall = true }
            }
            .sheet(isPresented: $isShowingPaywall) {
                PaywallView(habitLimit: AddHabitUseCase.freeHabitLimit)
            }
            // NEDEN? Kaydetme sürerken sheet'i aşağı çekip kapatmak yarım kayıt bırakabilir.
            .interactiveDismissDisabled(viewModel.isSaving)
        }
    }

    private var preview: some View {
        let draft = viewModel.draft
        let color = draft.color.color

        return HStack(spacing: 12) {
            Image(systemName: draft.icon)
                .font(.title2)
                .foregroundStyle(color)
                .frame(width: 48, height: 48)
                .background(color.opacity(0.15), in: .rect(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 2) {
                Text(draft.name.isEmpty ? "Habit name" : draft.name)
                    .font(.headline)
                    .foregroundStyle(draft.name.isEmpty ? .secondary : .primary)
                if !draft.details.isEmpty {
                    Text(draft.details)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
        .animation(.snappy, value: draft)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview")
    }

    private var symbols: [String] {
        // Düzenlenen alışkanlığın ikonu (ör. AI'dan gelmiş) listede yoksa kaybolmasın.
        HabitSymbols.all.contains(viewModel.icon)
            ? HabitSymbols.all
            : [viewModel.icon] + HabitSymbols.all
    }

    private var iconGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 44), spacing: 8)], spacing: 8) {
            ForEach(symbols, id: \.self) { symbol in
                let isSelected = viewModel.icon == symbol
                Button {
                    viewModel.icon = symbol
                } label: {
                    Image(systemName: symbol)
                        .font(.title3)
                        .frame(width: 44, height: 44)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .background(
                            isSelected ? viewModel.color.color : Color(.tertiarySystemFill),
                            in: .rect(cornerRadius: 10)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityLabel(symbol)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }

    private var colorGrid: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 36), spacing: 12)], spacing: 12) {
            ForEach(HabitColor.allCases, id: \.self) { color in
                let isSelected = viewModel.color == color
                Button {
                    viewModel.color = color
                } label: {
                    Circle()
                        .fill(color.color)
                        .frame(width: 36, height: 36)
                        .overlay {
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.caption.bold())
                                    .foregroundStyle(.white)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(color.rawValue.capitalized)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(.vertical, 4)
    }
}

// NEDEN #if DEBUG? Preview verisi (AppContainer.preview, Habit.previewList) sadece
// Debug derlemesinde var; Release derlemesi bunlar olmadan da derlenmeli.
#if DEBUG
#Preview("Create") {
    let container = AppContainer.preview()
    HabitFormView(viewModel: container.viewModelFactory.makeFormViewModel(mode: .create))
}

#Preview("Edit") {
    let container = AppContainer.preview()
    HabitFormView(viewModel: container.viewModelFactory.makeFormViewModel(mode: .edit(.previewList[0])))
}
#endif
