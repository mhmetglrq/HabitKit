//
//  KilimPattern.swift
//  HabitKit
//

import Foundation

/// Haftalık kilimin deseni: 9 sütun × 7 satır, her kare bir alışkanlık rengi.
nonisolated struct KilimPattern: Equatable, Identifiable, Sendable {
    static let columns = 9
    static let rows = 7

    /// Satırın dokunma sırası: ortadan kenarlara. N kare dokunduysa bu dizinin ilk N sütunu dolu.
    // NEDEN ortadan? Desenler ortaya göre simetrik; yarım satır da dengeli görünsün.
    static let weaveOrder = [4, 3, 5, 2, 6, 1, 7, 0, 8]
    /// `weaveRank[sütun]`: o sütunun satırda kaçıncı dokunduğu (0 = ilk).
    static let weaveRank: [Int] = (0..<columns).map { column in weaveOrder.firstIndex(of: column)! }

    let id: String
    let name: String
    /// `cells[row][column]`; satır 0 en alttaki satır, yani haftanın ilk günü.
    let cells: [[HabitColor]]

    func color(row: Int, column: Int) -> HabitColor {
        cells[row][column]
    }
}

extension KilimPattern {
    /// Tasarımdaki sırayla; haftalar bu sırayla döner.
    // NEDEN kodda, JSON dosyasında değil? Desenler saklanan haftalarda id ile anılıyor; bundle'dan
    // okunamayan bir dosya yüzünden kilimin hiç çizilememesi olmasın. Satırlar tasarım dosyasındaki
    // gibi yukarıdan aşağı yazıldı, `cells` için ters çevriliyor.
    static let all: [KilimPattern] = [
        make("eye", "Eye", ["GGGGGGGGG", "GGGGOGGGG", "GGGOPOGGG", "GGOPYPOGG", "GGGOPOGGG", "GGGGOGGGG", "GGGGGGGGG"]),
        make("hourglass", "Hourglass", ["BYOOOOOYB", "BBYOOOYBB", "BBBYOYBBB", "BBBBYBBBB", "BBBYOYBBB", "BBYOOOYBB", "BYOOOOOYB"]),
        make("river", "River", ["BPBMBMBPB", "MBPBMBPBM", "BMBPBPBMB", "PBMBPBMBP", "BPBMBMBPB", "MBPBMBPBM", "BMBPBPBMB"]),
        make("steps", "Steps", ["PPPPPPPPP", "PKKKKKKKP", "PKYYYYYKP", "PKYRRRYKP", "PKYYYYYKP", "PKKKKKKKP", "PPPPPPPPP"]),
        make("seeds", "Seeds", ["YYRYYYRYY", "OYYYOYYYO", "YYRYYYRYY", "OYYYOYYYO", "YYRYYYRYY", "OYYYOYYYO", "YYRYYYRYY"]),
        make("star", "Star", ["MGMMGMMGM", "MMGMGMGMM", "MMMGGGMMM", "GGGGYGGGG", "MMMGGGMMM", "MMGMGMGMM", "MGMMGMMGM"]),
    ]

    /// Saklanmış bir haftanın deseni; tanınmayan id'de ilk desen.
    static func pattern(id: String) -> KilimPattern {
        all.first { $0.id == id } ?? all[0]
    }

    /// Haftanın ilk gününe göre sıradaki desen.
    // NEDEN +4? Pazar ve pazartesi başlayan haftalar (aynı takvim haftası) aynı numarayı alsın;
    // böylece bölge ayarı değişince bu haftanın deseni değişmez. 28 Aralık 2026 haftası Eye.
    static func pattern(forWeekStarting start: CalendarDay) -> KilimPattern {
        let anchor = floorDivide(20815 + 4, 7)
        let week = floorDivide(start.dayNumber + 4, 7)
        let index = ((week - anchor) % all.count + all.count) % all.count
        return all[index]
    }

    private static func floorDivide(_ value: Int, _ divisor: Int) -> Int {
        value >= 0 ? value / divisor : -((-value + divisor - 1) / divisor)
    }

    private static func make(_ id: String, _ name: String, _ topToBottom: [String]) -> KilimPattern {
        let colors: [Character: HabitColor] = [
            "G": .green, "O": .orange, "B": .blue, "P": .purple,
            "Y": .yellow, "R": .red, "M": .mint, "K": .pink,
        ]
        let cells = topToBottom.reversed().map { row in row.map { colors[$0]! } }
        return KilimPattern(id: id, name: name, cells: cells)
    }
}
