//
//  KilimGrid.swift
//  HabitKit
//

import SwiftUI

/// 9 × 7 kilim. En alttaki satır haftanın ilk günü; satırlar soldan sağa dokunur.
struct KilimGrid: View {
    let week: KilimWeek
    /// Dokunmamış karenin desen rengi üzerindeki opaklığı: koyu kartta düşük, açık kartta biraz daha yüksek.
    var unwovenOpacity: Double = 0.2
    /// Kareler arası boşluğun kare boyuna oranı.
    var gapRatio: CGFloat = 0.2
    var celebration: KilimCelebration?

    private let columns = KilimPattern.columns
    private let rows = KilimPattern.rows

    var body: some View {
        GeometryReader { proxy in
            let cell = proxy.size.width / (CGFloat(columns) + CGFloat(columns - 1) * gapRatio)
            let gap = cell * gapRatio
            VStack(spacing: gap) {
                ForEach((0..<rows).reversed(), id: \.self) { row in
                    HStack(spacing: gap) {
                        ForEach(0..<columns, id: \.self) { column in
                            KilimCell(
                                color: week.pattern.color(row: row, column: column).field,
                                isWoven: week.isWoven(row: row, column: column),
                                column: column,
                                unwovenOpacity: unwovenOpacity,
                                celebration: celebration,
                                celebrates: celebrates(row: row),
                                celebrationDelay: celebrationDelay(row: row, column: column)
                            )
                            .frame(width: cell, height: cell)
                        }
                    }
                }
            }
        }
        .aspectRatio(
            (CGFloat(columns) + CGFloat(columns - 1) * gapRatio) / (CGFloat(rows) + CGFloat(rows - 1) * gapRatio),
            contentMode: .fit
        )
        .accessibilityHidden(true)
    }

    private func celebrates(row: Int) -> Bool {
        guard let celebration else { return false }
        return celebration.kind == .week || celebration.row == row
    }

    // Satır kutlaması soldan sağa, hafta kutlaması alttan yukarı çapraz bir dalga.
    private func celebrationDelay(row: Int, column: Int) -> Double {
        celebration?.kind == .week ? Double(row + column) * 0.035 : Double(column) * 0.03
    }
}

private struct KilimCell: View {
    let color: Color
    let isWoven: Bool
    let column: Int
    let unwovenOpacity: Double
    let celebration: KilimCelebration?
    let celebrates: Bool
    let celebrationDelay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1

    var body: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .fill(color.opacity(isWoven ? 1 : unwovenOpacity))
            // NEDEN kare başına animasyon? Hızlı arka arkaya işaretlemede her kare kendi son durumuna
            // doğru yeniden hedeflenir; ortak bir zamanlayıcı yok, sayı hep veriden geliyor.
            .animation(colorAnimation, value: isWoven)
            .scaleEffect(scale)
            // NEDEN keyframeAnimator değil? Kare başına keyframe zaman çizelgesi 63 karede (koleksiyonda
            // yüzlercesinde) uygulamayı sürekli "animasyonda" tutuyordu. Burada sadece değişen kare çalışır.
            .onChange(of: isWoven) { _, woven in
                if woven { pop(to: 1.2, after: weaveDelay) }
            }
            .onChange(of: celebration?.id) { _, id in
                if id != nil, celebrates { pop(to: 1.25, after: celebrationDelay + 0.25) }
            }
    }

    /// Kısa bir sıçrama; Reduce Motion'da yok. Arka arkaya gelirse son çağrı geçerli, sonunda hep 1.
    private func pop(to peak: CGFloat, after delay: Double) {
        guard !reduceMotion else { return }
        withAnimation(.spring(duration: 0.14).delay(delay)) {
            scale = peak
        } completion: {
            withAnimation(.spring(duration: 0.3, bounce: 0.5)) { scale = 1 }
        }
    }

    private var weaveDelay: Double { Double(column) * 0.03 }

    private var colorAnimation: Animation? {
        guard !reduceMotion else { return nil }
        return isWoven ? .easeOut(duration: 0.22).delay(weaveDelay) : .easeIn(duration: 0.15)
    }
}
