//
//  WeekSummaryCard.swift
//  HabitKit
//

import SwiftUI

struct WeekSummaryCard: View {
    let summary: WeekSummary
    @ScaledMetric(relativeTo: .title) private var columnHeight: CGFloat = 60

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) { title; Spacer(minLength: 8); subtitle }
                VStack(alignment: .leading, spacing: 4) { title; subtitle }
            }
            WeekColumns(summary: summary, height: columnHeight)
        }
        .padding(16)
        .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("WeekSummary")
    }

    private var title: some View {
        Text("\(summary.today?.completedColors.count ?? 0) of \(summary.today?.expectedCount ?? 0) done")
            .displayFont(.title2)
            .foregroundStyle(.white)
            .accessibilityAddTraits(.isHeader)
    }

    private var subtitle: some View {
        Text("Last 7 days")
            .font(.subheadline)
            .foregroundStyle(.white.opacity(0.65))
    }
}

#if DEBUG
#Preview {
    WeekSummaryCard(summary: .make(habits: Habit.previewList))
        .padding()
        .background(Color.appBackground)
}
#endif
