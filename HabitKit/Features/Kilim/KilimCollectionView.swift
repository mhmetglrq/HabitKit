//
//  KilimCollectionView.swift
//  HabitKit
//

import SwiftUI

/// "Your kilims": bu hafta ve saklanan biten haftalar.
struct KilimCollectionView: View {
    let current: KilimWeek
    let past: [KilimWeek]
    let today: CalendarDay

    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                header
                CurrentKilimCard(week: current, today: today)
                if past.isEmpty {
                    emptyState
                } else {
                    LazyVGrid(columns: gridColumns, spacing: 14) {
                        ForEach(past) { week in
                            PastKilimCard(week: week)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 24)
        }
        .background(Color.appBackground.ignoresSafeArea())
        .accessibilityIdentifier("KilimCollection")
    }

    private var gridColumns: [GridItem] {
        let count = dynamicTypeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: 14), count: count)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Your kilims")
                .displayFont(.largeTitle)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 12)
            Button("Close") { dismiss() }
                .font(.headline)
                .foregroundStyle(.primary)
                .frame(minHeight: Metrics.minTapTarget)
        }
        .padding(.top, 20)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Finished weeks appear here")
                .font(.headline)
            Text("Each week weaves a new pattern. When this one ends, it's kept here as it was.")
                .font(.subheadline)
                .foregroundStyle(Color.secondaryText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("kilim-empty")
    }
}

private struct CurrentKilimCard: View {
    let week: KilimWeek
    let today: CalendarDay
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(week.pattern.name)
                    .displayFont(.title2)
                Spacer(minLength: 8)
                Text("This week")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
            }
            .foregroundStyle(.white)
            // NEDEN overlay? Etiket sütunu ızgaranın yüksekliğini paylaşsın, satırlarla hizalı kalsın.
            // En büyük yazı boyutlarında etiketler satırlara sığmıyor; orada gizli.
            if dynamicTypeSize.isAccessibilitySize {
                KilimGrid(week: week, unwovenOpacity: 0.2)
            } else {
                KilimGrid(week: week, unwovenOpacity: 0.2)
                    .padding(.trailing, 46)
                    .overlay(alignment: .trailing) { dayLabels }
            }
        }
        .padding(16)
        .background(Color.summarySurface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This week, \(week.pattern.name)")
        .accessibilityValue(rowsDescription)
        .accessibilityIdentifier("KilimCurrent")
    }

    private var dayLabels: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach((0..<KilimPattern.rows).reversed(), id: \.self) { row in
                let day = week.day(at: row)
                Text(day.date(), format: .dateTime.weekday(.abbreviated))
                    .font(.caption.weight(day == today ? .bold : .regular))
                    .foregroundStyle(.white.opacity(day == today ? 1 : 0.6))
                    .frame(maxHeight: .infinity)
            }
        }
        .frame(width: 36)
    }

    private var rowsDescription: String {
        (0..<KilimPattern.rows).map { row in
            let name = week.day(at: row).date().formatted(.dateTime.weekday(.wide))
            return "\(name) \(week.rows[row]) of \(KilimPattern.columns)"
        }.joined(separator: ", ")
    }
}

private struct PastKilimCard: View {
    let week: KilimWeek
    /// Paylaşım penceresinde kilimin kendisi görünsün; kart ekrana gelince bir kez çizilir.
    @State private var preview: Image?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            KilimGrid(week: week, unwovenOpacity: 0.28)
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(week.pattern.name)
                        .font(.headline)
                    Text(range)
                        .font(.subheadline)
                        .foregroundStyle(Color.secondaryText)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(week.pattern.name), \(range)")
                .accessibilityValue("\(week.wovenCount) of \(KilimWeek.cellCount) squares woven")
                .accessibilityIdentifier("KilimWeek")
                Spacer(minLength: 0)
                // Hikâye boyutunda görsel; alışkanlık adları yok.
                ShareLink(item: KilimShareImage(week: week),
                          preview: SharePreview("\(week.pattern.name) kilim", image: preview ?? Image(systemName: "square.grid.3x3.fill"))) {
                    Image(systemName: "square.and.arrow.up")
                        .font(.body.weight(.semibold))
                        .frame(width: Metrics.minTapTarget, height: Metrics.minTapTarget)
                }
                .foregroundStyle(.primary)
                .padding(.top, -10)
                .padding(.trailing, -10)
                .accessibilityLabel("Share \(week.pattern.name) kilim")
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.surface, in: .rect(cornerRadius: Radius.card, style: .continuous))
        .accessibilityElement(children: .contain)
        .task(id: week) { preview = KilimShareImage(week: week).preview() }
    }

    private var range: String {
        let start = week.weekStart.date()
        let end = week.weekStart.adding(days: KilimPattern.rows - 1).date()
        return (start..<end).formatted(.interval.day().month(.abbreviated))
    }
}
