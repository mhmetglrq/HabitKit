//
//  KilimGrid.swift
//  HabitKit
//

import SwiftUI
import WidgetKit

/// 9 × 7 kilim. En alttaki satır haftanın ilk günü; satırlar ortadan kenarlara dokunur.
/// Uygulama ve büyük widget aynı çizimi kullanır.
struct KilimGrid: View {
    let week: KilimWeek
    /// Dokunmamış karenin desen rengi üzerindeki opaklığı: koyu kartta düşük, açık kartta biraz daha yüksek.
    var unwovenOpacity: Double = 0.2
    /// Kareler arası boşluğun kare boyuna oranı.
    var gapRatio: CGFloat = 0.2
    var celebration: KilimCelebration?
    /// Widget'ın tinted ve clear görünümü: renk yok, dokunmuş/dokunmamış ayrımı opaklıkla.
    var isAccented = false
    var accentedUnwovenOpacity: Double = 0.2
    /// Verilirse kilim verilen alanın ortasına yerleşir ve kareler boyuna en fazla bu oranda uzar
    /// (0.1 = %10). Büyük widget'ta boşluğu biraz daha doldurmak için. nil: kareler tam kare.
    var maxStretch: CGFloat?

    private let columns = KilimPattern.columns
    private let rows = KilimPattern.rows

    /// Köşe yuvarlaklığının kare boyuna oranı.
    static let cornerRatio: CGFloat = 0.25

    var body: some View {
        if let maxStretch {
            GeometryReader { proxy in
                let cell = Self.cellSize(in: proxy.size, gapRatio: gapRatio, maxStretch: maxStretch)
                let gap = cell.width * gapRatio
                grid(cell: cell)
                    .frame(width: cell.width * CGFloat(columns) + gap * CGFloat(columns - 1),
                           height: cell.height * CGFloat(rows) + gap * CGFloat(rows - 1))
                    .frame(width: proxy.size.width, height: proxy.size.height)
            }
        } else {
            grid.aspectRatio(
                (CGFloat(columns) + CGFloat(columns - 1) * gapRatio) / (CGFloat(rows) + CGFloat(rows - 1) * gapRatio),
                contentMode: .fit
            )
        }
    }

    /// Alana sığan en büyük kare; kalan yükseklik varsa kare boyuna en fazla `maxStretch` uzar.
    /// Boşluklar karenin enine göre sabit.
    static func cellSize(in size: CGSize, gapRatio: CGFloat, maxStretch: CGFloat) -> CGSize {
        let columns = CGFloat(KilimPattern.columns), rows = CGFloat(KilimPattern.rows)
        let byWidth = size.width / (columns + (columns - 1) * gapRatio)
        let byHeight = size.height / (rows + (rows - 1) * gapRatio)
        let side = max(0, min(byWidth, byHeight))
        let gap = side * gapRatio
        let fillHeight = (size.height - gap * (rows - 1)) / rows
        return CGSize(width: side, height: min(side * (1 + maxStretch), max(side, fillHeight)))
    }

    private var grid: some View {
        GeometryReader { proxy in
            let side = proxy.size.width / (CGFloat(columns) + CGFloat(columns - 1) * gapRatio)
            grid(cell: CGSize(width: side, height: side))
        }
    }

    private func grid(cell size: CGSize) -> some View {
        let cell = size.width
        let cellHeight = size.height
        let gap = cell * gapRatio
        return VStack(spacing: gap) {
            ForEach((0..<rows).reversed(), id: \.self) { row in
                HStack(spacing: gap) {
                    ForEach(0..<columns, id: \.self) { column in
                        KilimCell(
                            color: week.pattern.color(row: row, column: column).field,
                            isWoven: week.isWoven(row: row, column: column),
                            size: cell,
                            accentedOpacity: week.pattern.accentedOpacity(row: row, column: column),
                            weaveRank: KilimPattern.weaveRank[column],
                            unwovenOpacity: isAccented ? accentedUnwovenOpacity : unwovenOpacity,
                            isAccented: isAccented,
                            celebration: celebration,
                            celebrates: celebrates(row: row),
                            waveDelay: waveDelay(row: row, column: column)
                        )
                        .frame(width: cell, height: cellHeight)
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func celebrates(row: Int) -> Bool {
        guard let celebration else { return false }
        return celebration.kind == .week || celebration.row == row
    }

    // Işık dalgası dokuma gibi ortadan yayılır; hafta kutlamasında alttan yukarı da ilerler.
    private func waveDelay(row: Int, column: Int) -> Double {
        let rank = Double(KilimPattern.weaveRank[column])
        return celebration?.kind == .week ? (Double(row) * 2 + rank) * 0.035 : rank * 0.045
    }
}

private struct KilimCell: View {
    let color: Color
    let isWoven: Bool
    let size: CGFloat
    let accentedOpacity: Double
    let weaveRank: Int
    let unwovenOpacity: Double
    let isAccented: Bool
    let celebration: KilimCelebration?
    let celebrates: Bool
    let waveDelay: Double

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1
    @State private var glow: Double = 0

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * KilimGrid.cornerRatio, style: .continuous)
        shape
            // Tinted/clear'da desen, dokunmuş karelerin kademeli opaklığıyla okunur.
            .fill(isAccented
                  ? Color.white.opacity(isWoven ? accentedOpacity : unwovenOpacity)
                  : color.opacity(isWoven ? 1 : unwovenOpacity))
            .widgetAccentable(isAccented && isWoven)
            .overlay { shape.fill(.white.opacity(glow)) }
            // NEDEN kare başına animasyon? Hızlı arka arkaya işaretlemede her kare kendi son durumuna
            // doğru yeniden hedeflenir; ortak bir zamanlayıcı yok, sayı hep veriden geliyor.
            .animation(colorAnimation, value: isWoven)
            .scaleEffect(scale)
            // NEDEN keyframeAnimator değil? Kare başına keyframe zaman çizelgesi 63 karede (koleksiyonda
            // yüzlercesinde) uygulamayı sürekli "animasyonda" tutuyordu. Burada sadece değişen kare çalışır.
            .onChange(of: isWoven) { _, woven in
                if woven { pop(after: weaveDelay) }
            }
            .onChange(of: celebration?.id) { _, id in
                if id != nil, celebrates { shine(after: waveDelay) }
            }
    }

    private var weaveDelay: Double { Double(weaveRank) * 0.03 }

    private var colorAnimation: Animation? {
        guard !reduceMotion else { return nil }
        return isWoven ? .easeOut(duration: 0.22).delay(weaveDelay) : .easeIn(duration: 0.15)
    }

    /// Dokununca kısa bir sıçrama; Reduce Motion'da yok. Arka arkaya gelirse son çağrı geçerli, sonunda hep 1.
    private func pop(after delay: Double) {
        guard !reduceMotion else { return }
        withAnimation(.spring(duration: 0.14).delay(delay)) {
            scale = 1.2
        } completion: {
            withAnimation(.spring(duration: 0.3, bounce: 0.5)) { scale = 1 }
        }
    }

    /// Kutlamadaki ışık dalgası; Reduce Motion'da yok.
    private func shine(after delay: Double) {
        guard !reduceMotion else { return }
        // Yeni dokunan karelerin rengi otursun, dalga ondan sonra geçsin.
        withAnimation(.easeOut(duration: 0.16).delay(delay + 0.3)) {
            glow = 0.75
        } completion: {
            withAnimation(.easeIn(duration: 0.4)) { glow = 0 }
        }
    }
}
