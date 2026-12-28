//
//  MonthCalendarView.swift
//  HabitKit
//

import SwiftUI

struct MonthCalendarView: View {
    let viewModel: HabitDetailViewModel
    let ink: Color
    let field: Color

    private let spacing: CGFloat = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: spacing), count: 7), spacing: spacing) {
                ForEach(Array(viewModel.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .accessibilityHidden(true)
                }
                ForEach(Array(viewModel.monthDays.enumerated()), id: \.offset) { _, date in
                    if let date {
                        DayCell(
                            date: date,
                            isCompleted: viewModel.isCompleted(on: date),
                            isPaused: viewModel.isPaused(on: date),
                            isToday: viewModel.isToday(date),
                            isFuture: viewModel.isFuture(date),
                            ink: ink,
                            field: field
                        ) {
                            Task { await viewModel.toggle(on: date) }
                        }
                    } else {
                        Color.clear.frame(minHeight: Metrics.minTapTarget)
                    }
                }
            }
            // NEDEN üst sınır? Yedi sütunlu hücreler ekran genişliğiyle sınırlı; daha büyük rakam
            // "…" olarak kesiliyordu. Tam tarih ve durum VoiceOver etiketinde okunuyor.
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            // Ay değişince hücreler kaymak yerine yumuşakça yenilensin.
            .id(viewModel.displayedMonth)
            .transition(.opacity)
        }
        .animation(.snappy, value: viewModel.displayedMonth)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            // Ay adı oklarla aynı satıra sığmıyorsa (en büyük yazı boyutları) oklar alta iner.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 4) {
                    monthTitle.fixedSize()
                    Spacer(minLength: 8)
                    chevrons
                }
                VStack(alignment: .leading, spacing: 4) {
                    monthTitle
                    chevrons
                }
            }

            Text("Tap a day to change it")
                .font(.subheadline)
        }
    }

    private var monthTitle: some View {
        Text(viewModel.displayedMonth, format: monthFormat)
            .displayFont(.title3)
            .accessibilityAddTraits(.isHeader)
    }

    private var chevrons: some View {
        HStack(spacing: 4) {
            Button(action: viewModel.showPreviousMonth) {
                Image(systemName: "chevron.left")
            }
            .disabled(!viewModel.canShowPreviousMonth)
            .accessibilityLabel("Previous month")

            Button(action: viewModel.showNextMonth) {
                Image(systemName: "chevron.right")
            }
            .disabled(!viewModel.canShowNextMonth)
            .accessibilityLabel("Next month")
        }
        .buttonStyle(ChevronButtonStyle())
    }

    // Bu yılın ayında sadece ay adı; geçmiş yıllarda karışmasın diye yıl da.
    private var monthFormat: Date.FormatStyle {
        let isThisYear = Calendar.current.isDate(viewModel.displayedMonth, equalTo: viewModel.today, toGranularity: .year)
        return isThisYear ? .dateTime.month(.wide) : .dateTime.month(.wide).year()
    }
}

private struct ChevronButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .frame(width: Metrics.minTapTarget, height: Metrics.minTapTarget)
            .contentShape(.rect)
            .opacity(isEnabled ? (configuration.isPressed ? 0.5 : 1) : 0.3)
    }
}

private struct DayCell: View {
    let date: Date
    let isCompleted: Bool
    let isPaused: Bool
    let isToday: Bool
    let isFuture: Bool
    let ink: Color
    let field: Color
    let action: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        Button(action: action) {
            Text(date, format: .dateTime.day())
                .font(.system(.headline, weight: .heavy).width(.expanded))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(isCompleted ? field : ink)
                .frame(maxWidth: .infinity, minHeight: Metrics.minTapTarget)
                .aspectRatio(1, contentMode: .fit)
                .background {
                    if isCompleted {
                        shape.fill(ink)
                    } else if isPaused && !isFuture {
                        // Grid'deki gibi: duraklatılmış gün içi boş çerçeve.
                        shape.strokeBorder(ink.opacity(0.6), lineWidth: 2.5)
                    } else if !isFuture {
                        shape.fill(ink.opacity(Metrics.emptyOpacity))
                    }
                }
                // Bugün: hücrenin dışında boşluklu bir halka, dolu da olsa boş da olsa görünsün.
                .padding(isToday ? 3 : 0)
                .overlay {
                    if isToday {
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .strokeBorder(ink, lineWidth: 2.5)
                    }
                }
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .disabled(isFuture)
        .sensoryFeedback(.selection, trigger: isCompleted)
        .accessibilityLabel(date.formatted(date: .abbreviated, time: .omitted))
        .accessibilityValue(isCompleted ? "Done" : isPaused ? "Paused" : "Not done")
        .accessibilityAddTraits(isCompleted ? .isSelected : [])
    }
}
