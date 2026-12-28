//
//  WeekColumns.swift
//  HabitKit
//

import SwiftUI

// 7 günlük özetin sütunları. Kart ve (B'de) büyük widget aynı çizimi kullansın diye ayrı.
struct WeekColumns: View {
    let summary: WeekSummary
    var height: CGFloat = 60
    var emptyColor: Color = .summaryEmpty
    var labelColor: Color = .white

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            ForEach(summary.days) { day in
                let isToday = day.id == summary.today?.id
                VStack(spacing: 6) {
                    column(for: day, isToday: isToday)
                    // En büyük boyutlarda "Tue" yedi dar sütuna sığmıyor; tek harfe iniyoruz.
                    // Tam gün adı VoiceOver etiketinde zaten var.
                    Text(day.date, format: .dateTime.weekday(dynamicTypeSize.isAccessibilitySize ? .narrow : .abbreviated))
                        .font(.subheadline.weight(isToday ? .heavy : .semibold))
                        .foregroundStyle(labelColor.opacity(isToday ? 1 : 0.7))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel(for: day))
            }
        }
    }

    private func column(for day: WeekSummary.Day, isToday: Bool) -> some View {
        let count = max(summary.habitCount, 1)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        // Yapılanlar alttan üste, listedeki sırayla dizilir; kalan dilimler boş renkte.
        // Dilimler arası ince boşluk: aynı renkli komşu alışkanlıklar tek dilim gibi görünmesin.
        return VStack(spacing: 2) {
            ForEach((0..<count).reversed(), id: \.self) { slot in
                Rectangle()
                    .fill(slot < day.completedColors.count ? day.completedColors[slot].field : emptyColor)
            }
        }
        .frame(height: height)
        .clipShape(shape)
        .overlay {
            if isToday {
                shape.strokeBorder(labelColor, lineWidth: 2.5)
            }
        }
    }

    private func accessibilityLabel(for day: WeekSummary.Day) -> String {
        let weekday = day.date.formatted(.dateTime.weekday(.wide))
        return "\(weekday), \(day.completedColors.count) of \(summary.habitCount) done"
    }
}
