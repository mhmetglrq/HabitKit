//
//  StaticHabitGrid.swift
//  HabitKit
//

import SwiftUI

// GitHub tarzı grid: sütunlar haftalar, satırlar haftanın günleri, en sağda bu hafta.
// NEDEN kaydırmasız? Widget'larda ScrollView çalışmıyor ve yeni tasarımda kartlar grid'in
// tamamını gösteriyor. Hücre boyutu verilen genişliğe göre hesaplanıyor.
struct StaticHabitGrid: View {
    let weeks: Int
    let color: Color
    let isFilled: (Date) -> Bool
    var today: Date = .now
    var emptyOpacity: Double = Metrics.emptyOpacity
    /// Duraklatılmış gün: içi boş çerçeve.
    var isPaused: (Date) -> Bool = { _ in false }
    var calendar: Calendar = .current

    // Hücreler arası boşluğun hücreye oranı; tasarımdaki sıklığa yakın.
    private let gapRatio: CGFloat = 0.28

    var body: some View {
        let columns = Self.columns(weeks: weeks, today: today, calendar: calendar)

        GeometryReader { proxy in
            let cell = proxy.size.width / (CGFloat(weeks) + CGFloat(weeks - 1) * gapRatio)
            let gap = cell * gapRatio

            HStack(alignment: .top, spacing: gap) {
                ForEach(columns.indices, id: \.self) { column in
                    VStack(spacing: gap) {
                        ForEach(0..<7, id: \.self) { row in
                            cellView(date: columns[column][row], size: cell)
                        }
                    }
                }
            }
        }
        // NEDEN aspectRatio? GeometryReader kendi yüksekliğini bilmiyor; oran verince
        // genişlikten yüksekliği SwiftUI hesaplıyor ve kart doğru boyda kalıyor.
        .aspectRatio(
            (CGFloat(weeks) + CGFloat(weeks - 1) * gapRatio) / (7 + 6 * gapRatio),
            contentMode: .fit
        )
        // Grid görsel bir özet; VoiceOver yüzlerce hücrede durmasın. Bilgi kartın metinlerinde var.
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func cellView(date: Date?, size: CGFloat) -> some View {
        if let date {
            // NEDEN renk değil opaklık? Widget'ın tinted görünümünde renk kayboluyor ama
            // opaklık farkı kalıyor; dolu/boş ayrımı her görünümde aynı yolla yapılsın.
            let shape = RoundedRectangle(cornerRadius: size * 0.3)
            Group {
                if isFilled(date) {
                    shape.fill(color)
                } else if isPaused(date) {
                    // NEDEN çerçeve? Kaçırılan günden ayrılsın ama dolu gibi de görünmesin;
                    // tinted görünümde de şekil farkı kalır.
                    shape.strokeBorder(color.opacity(0.6), lineWidth: max(1, size * 0.16))
                } else {
                    shape.fill(color.opacity(emptyOpacity))
                }
            }
            .frame(width: size, height: size)
        } else {
            Color.clear.frame(width: size, height: size)
        }
    }

    /// Verilen alana sığan en çok hafta: hücreler yüksekliğe göre boyutlanır, sütunlar genişliği doldurur.
    /// En az 1 hafta.
    static func weeksToFill(width: CGFloat, height: CGFloat, gapRatio: CGFloat = 0.28) -> Int {
        guard width > 0, height > 0 else { return 1 }
        let cell = height / (7 + 6 * gapRatio)
        // genişlik = hafta × hücre + (hafta − 1) × boşluk  →  hafta = (genişlik + boşluk) / (hücre + boşluk)
        let gap = cell * gapRatio
        return max(1, Int(((width + gap) / (cell + gap)).rounded(.down)))
    }

    /// Her sütun bir hafta (7 gün, haftanın ilk gününden başlar). Bu haftanın gelecek günleri nil.
    static func columns(weeks: Int, today: Date, calendar: Calendar) -> [[Date?]] {
        let todayStart = calendar.startOfDay(for: today)
        // NEDEN firstWeekday? Türkiye'de hafta pazartesi, ABD'de pazar başlıyor.
        let weekday = calendar.component(.weekday, from: todayStart)
        let daysFromWeekStart = (weekday - calendar.firstWeekday + 7) % 7
        let startOfThisWeek = calendar.date(byAdding: .day, value: -daysFromWeekStart, to: todayStart)!
        let start = calendar.date(byAdding: .weekOfYear, value: -(weeks - 1), to: startOfThisWeek)!

        return (0..<weeks).map { week in
            (0..<7).map { day in
                let date = calendar.date(byAdding: .day, value: week * 7 + day, to: start)!
                return date > todayStart ? nil : date
            }
        }
    }
}

#Preview {
    let done = Set((0..<180).compactMap { offset in
        Bool.random() ? Calendar.current.startOfDay(for: .now.addingTimeInterval(Double(-offset) * 86_400)) : nil
    })
    StaticHabitGrid(weeks: 26, color: HabitColor.green.ink, isFilled: { done.contains($0) })
        .padding()
        .background(HabitColor.green.field)
}
