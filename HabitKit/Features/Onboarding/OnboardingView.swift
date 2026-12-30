//
//  OnboardingView.swift
//  HabitKit
//

import SwiftUI

/// İlk açılış: en fazla 3 kısa ekran, her ekranda atlanabilir.
struct OnboardingView: View {
    @State private var viewModel: OnboardingViewModel
    @State private var page = 0
    @Environment(\.dismiss) private var dismiss

    init(viewModel: OnboardingViewModel) {
        _viewModel = State(initialValue: viewModel)
    }

    private static let sample = KilimWeek(
        weekStart: CalendarDay(year: 2026, month: 12, day: 28), patternID: "eye", rows: [9, 9, 9, 6, 2, 0, 0]
    )

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button("Skip") {
                    viewModel.skip()
                    dismiss()
                }
                .font(.headline)
                .foregroundStyle(Color.secondaryText)
                .frame(minHeight: Metrics.minTapTarget)
            }
            .padding(.horizontal, 20)

            TabView(selection: $page) {
                welcome.tag(0)
                howItWorks.tag(1)
                presets.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            Button(action: next) {
                Text(primaryTitle)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.pill())
            .disabled(viewModel.isSaving)
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .alert("Something went wrong", isPresented: Binding(
            get: { viewModel.errorMessage != nil }, set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private var primaryTitle: String {
        guard page == 2 else { return "Continue" }
        switch viewModel.selected.count {
        case 0: return "Start Empty"
        case 1: return "Add 1 Habit"
        default: return "Add \(viewModel.selected.count) Habits"
        }
    }

    private func next() {
        guard page == 2 else {
            withAnimation { page += 1 }
            return
        }
        Task {
            if await viewModel.finish() { dismiss() }
        }
    }

    // MARK: - Ekranlar

    private var welcome: some View {
        onboardingPage(title: "Weave your week",
             message: "Every habit you finish weaves squares into this week's kilim.") {
            KilimGrid(week: Self.sample, unwovenOpacity: 0.2)
                .padding(20)
                .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        }
    }

    private var howItWorks: some View {
        onboardingPage(title: "One row a day",
             message: "Do everything due today and the row is complete. Finished weeks are kept as they were.") {
            KilimGrid(week: KilimWeek(weekStart: Self.sample.weekStart, patternID: "star", rows: Array(repeating: 9, count: 7)),
                      unwovenOpacity: 0.2)
                .padding(20)
                .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        }
    }

    private var presets: some View {
        onboardingPage(title: "Pick a few to start",
             message: viewModel.selectionLimit < HabitPreset.all.count
                ? "Choose up to \(viewModel.selectionLimit). You can change them any time."
                // Sınır yokken de az sayıyla başlamayı öneriyoruz; hepsini seçmek engellenmez.
                : "Two or three is a good start. You can add more any time.") {
            // NEDEN tek sütun? İki sütunda "Meditate" gibi adlar kelimenin ortasından bölünüyordu.
            VStack(spacing: 10) {
                ForEach(HabitPreset.all) { preset in
                    presetButton(preset)
                }
            }
        }
    }

    private func presetButton(_ preset: HabitPreset) -> some View {
        let selected = viewModel.isSelected(preset)
        return Button { viewModel.toggle(preset) } label: {
            HStack(spacing: 10) {
                HabitIcon(name: preset.icon)
                    .font(.title3)
                // Tek satır; sığmazsa kelimeyi bölmek yerine yazı küçülür.
                Text(preset.name)
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .allowsTightening(true)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
            }
            .foregroundStyle(preset.color.ink)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(preset.color.field.opacity(selected ? 1 : 0.45), in: .rect(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.canSelect(preset))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func onboardingPage<Content: View>(title: String, message: String, @ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .displayFont(.largeTitle)
                        .accessibilityAddTraits(.isHeader)
                    Text(message)
                        .font(.title3)
                        .foregroundStyle(Color.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                content()
            }
            .padding(.horizontal, 20)
            .padding(.top, 12)
            .padding(.bottom, 48)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}
