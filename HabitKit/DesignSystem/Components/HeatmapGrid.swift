//
//  HeatmapGrid.swift
//  HabitKit
//
//  Created by Mehmet Güler on 19.11.2026.
//

import Foundation
// DesignSystem/Components/HeatmapGrid.swift
import SwiftUI

// GitHub tarzı grid: sütunlar haftalar, satırlar haftanın günleri. En sağda bu hafta var.
struct HeatmapGrid: View {
    let weeks: Int
    let color: Color

    // NEDEN Habit değil de closure?
    // Bileşen Habit'i tanımıyor, sadece "bu gün ne kadar boyansın (0...1)?" diye soruyor.
    // Böylece aynı grid hem tek alışkanlık (0 ya da 1) hem Life Grid (o günkü tamamlanma oranı)
    // için çalışıyor ve DesignSystem Domain'e bağımlı olmuyor. Flutter'daki builder callback'i gibi.
    let intensity: (Date) -> Double

    // NEDEN `var` ve varsayılan değer? Çağıran isterse değiştirebilir, istemezse yazmaz.
    // Struct'ın otomatik init'i varsayılanlı alanları opsiyonel parametre yapıyor.
    var cellSize: CGFloat = 12
    var spacing: CGFloat = 3
    var onTap: ((Date) -> Void)? = nil
    // NEDEN parametre? `.now`'ı body içinde okusaydık gece yarısı geçince SwiftUI'ın
    // yeniden çizmesi için bir sebep olmazdı. Çağıran günü değiştirince grid de kayar.
    var today: Date = .now

    private let calendar = Calendar.current

    // NEDEN `some View`? "Bir View döndürüyorum ama tam tipini söylemiyorum." Gerçek tip
    // SwiftUI'ın iç içe oluşturduğu çok uzun bir generic tip. `some` derleyicinin onu
    // bilmesini ama bizim yazmamamızı sağlıyor. Flutter'da her şey `Widget` döndürüyor;
    // Swift'te ise tip korunuyor ve bu, SwiftUI'ın diff'leri hızlı yapmasını sağlıyor.
    var body: some View {
        let cells = makeCells()
        let today = calendar.startOfDay(for: self.today)

        ScrollView(.horizontal, showsIndicators: false) {
            // NEDEN LazyHGrid? Önce DİKEY dolduruyor: 7 satır verdik, ilk 7 hücre ilk sütunu
            // (ilk haftayı) oluşturuyor, sonra sağa geçiyor. GitHub düzenini bedavaya bu sağlıyor.
            // "Lazy" = sadece ekranda görünen hücreleri oluşturur (ListView.builder gibi).
            LazyHGrid(
                rows: Array(repeating: GridItem(.fixed(cellSize), spacing: spacing), count: 7),
                spacing: spacing
            ) {
                // NEDEN `cells.indices`, `id: \.self`? Gelecek günler nil olduğu için Date'i id
                // olarak kullanamıyoruz. Index sabit ve benzersiz; bu durumda güvenli.
                ForEach(cells.indices, id: \.self) { index in
                    if let date = cells[index] {
                        let cell = HeatmapCell(
                            value: intensity(date),
                            color: color,
                            size: cellSize,
                            isToday: date == today
                        )
                        // NEDEN? VoiceOver kullanan biri hücrenin hangi gün olduğunu duyabilsin.
                        .accessibilityLabel(date.formatted(date: .abbreviated, time: .omitted))

                        // NEDEN koşullu? Boş bir onTapGesture bile dokunuşu yutar; grid bir kartın
                        // içindeyken kartın kendi tap'i (detaya gitme) hiç tetiklenmezdi.
                        if let onTap {
                            cell
                                .contentShape(.rect)
                                .onTapGesture { onTap(date) }
                                .accessibilityAddTraits(.isButton)
                        } else {
                            cell
                        }
                    } else {
                        // Bu haftanın gelecek günleri: yer tutsun ama görünmesin.
                        Color.clear.frame(width: cellSize, height: cellSize)
                    }
                }
            }
        }
        // NEDEN? Grid açılışta en sağdan (bugünden) başlasın. Flutter'da
        // ScrollController.jumpTo(maxScrollExtent) ile uğraştığın şeyin tek satırlık karşılığı.
        .defaultScrollAnchor(.trailing)
        // NEDEN? Dokunulamayan bir grid'de VoiceOver yüzlerce hücrede tek tek durmasın;
        // bu bilgi (seri, bugünün yüzdesi) çağıranın ekranında zaten özet olarak var.
        .accessibilityHidden(onTap == nil)
        // NEDEN sabit yükseklik? ScrollView içeriğin boyunu kendisi bilemez; vermezsek
        // kart içinde gereğinden fazla yer kaplar.
        .frame(height: cellSize * 7 + spacing * 6)
    }

    // İlk haftanın başından bugüne kadar olan günler. Bu haftanın gelecek günleri nil.
    // NEDEN `[Date?]`? Grid'in dikdörtgen kalması için her sütunda 7 hücre olmalı.
    private func makeCells() -> [Date?] {
        let today = calendar.startOfDay(for: self.today)

        // NEDEN firstWeekday? Türkiye'de hafta pazartesi, ABD'de pazar başlıyor.
        // Calendar.current'tan aldığımız için grid her ülkede doğru hizalanıyor.
        // `weekday - 1` gibi sabit bir hesap yazsaydık bir yerde bozulurdu.
        let weekday = calendar.component(.weekday, from: today)
        let daysFromWeekStart = (weekday - calendar.firstWeekday + 7) % 7
        let startOfThisWeek = calendar.date(byAdding: .day, value: -daysFromWeekStart, to: today)!
        let start = calendar.date(byAdding: .weekOfYear, value: -(weeks - 1), to: startOfThisWeek)!

        return (0..<weeks * 7).map { offset in
            let date = calendar.date(byAdding: .day, value: offset, to: start)!
            return date > today ? nil : date
        }
    }
}

// NEDEN private ve ayrı struct? Tek bir hücrenin görünümü sadece bu dosyayı ilgilendiriyor.
// Ayrı struct olması SwiftUI'ın değişmeyen hücreleri yeniden çizmemesini de sağlıyor.
private struct HeatmapCell: View {
    let value: Double
    let color: Color
    let size: CGFloat
    let isToday: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.25)
            // NEDEN 0.35 + 0.65 * value? Boş gün çok soluk (0.12), en düşük dolu gün bile
            // belirgin (0.35), tam dolu gün tam renk (1.0). Yoksa %10'luk günler görünmezdi.
            .fill(value == 0 ? color.opacity(0.12) : color.opacity(0.35 + 0.65 * value))
            .frame(width: size, height: size)
            .overlay {
                if isToday {
                    RoundedRectangle(cornerRadius: size * 0.25)
                        .strokeBorder(.primary.opacity(0.6), lineWidth: 1)
                }
            }
            // NEDEN? Hücre işaretlenince renk yumuşak geçsin. AnimatedContainer'ın karşılığı,
            // ama herhangi bir View'a eklenebiliyor.
            .animation(.snappy, value: value)
    }
}

// NEDEN #Preview? Uygulamayı çalıştırmadan bileşeni Xcode'da canlı görmek için.
// Flutter'daki hot reload'dan farklı olarak her bileşen kendi başına önizlenebiliyor.
#Preview("Single habit") {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: .now)
    let done = Set((0..<140).compactMap { offset in
        Bool.random() ? calendar.date(byAdding: .day, value: -offset, to: today) : nil
    })

    HeatmapGrid(weeks: 20, color: .green) { done.contains($0) ? 1 : 0 }
        .padding()
}

#Preview("Life Grid") {
    HeatmapGrid(weeks: 52, color: .indigo, intensity: { _ in Double.random(in: 0...1) }, cellSize: 10)
        .padding()
}
