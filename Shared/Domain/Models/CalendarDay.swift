//
//  CalendarDay.swift
//  HabitKit
//

import Foundation

/// Saat diliminden bağımsız takvim günü (yyyy-MM-dd).
// NEDEN Date değil? Günler önceden yerel gece yarısının Date'i olarak saklanıyordu; kullanıcı
// saat dilimi değiştirince aynı an başka bir güne düşüyor, işaretli gün kayıyordu. Gün artık
// bir an değil, takvimdeki bir tarih.
// NEDEN hep miladi? Cihaz Budist ya da Hicri takvimde olsa da saklanan değer ve gün aritmetiği
// aynı kalsın. Hafta başı gibi bölgesel ayarlar yine kullanıcının takviminden okunur.
nonisolated struct CalendarDay: Hashable, Comparable, Codable, Sendable, CustomStringConvertible {
    let year: Int
    let month: Int
    let day: Int

    init(year: Int, month: Int, day: Int) {
        self.year = year
        self.month = month
        self.day = day
    }

    /// Verilen anın, verilen saat dilimindeki (varsayılan: cihazın şimdiki) miladi günü.
    init(_ date: Date, timeZone: TimeZone = .current) {
        let components = Self.gregorian(timeZone).dateComponents([.year, .month, .day], from: date)
        self.init(year: components.year!, month: components.month!, day: components.day!)
    }

    /// `yyyy-MM-dd`; geçersizse nil.
    init?(string: String) {
        let parts = string.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3, (1...12).contains(parts[1]), (1...31).contains(parts[2]) else { return nil }
        let candidate = CalendarDay(year: parts[0], month: parts[1], day: parts[2])
        // 2026-02-31 gibi takvimde olmayan günleri reddet.
        guard candidate.adding(days: 0) == candidate else { return nil }
        self = candidate
    }

    /// Eski biçimden (yerel gece yarısının Date'i) dönüşüm.
    // NEDEN +12 saat? Değer, işaretlendiği saat diliminin gece yarısı. En yakın gece yarısına
    // yuvarlamak, kullanıcı o günden beri ±12 saate kadar farklı bir saat dilimine geçmiş olsa
    // da doğru günü verir (İstanbul gece yarısı New York'ta önceki günün 16:00'sı).
    static func fromLegacyMidnight(_ date: Date, timeZone: TimeZone = .current) -> CalendarDay {
        CalendarDay(date.addingTimeInterval(12 * 60 * 60), timeZone: timeZone)
    }

    static func today(now: Date = .now, timeZone: TimeZone = .current) -> CalendarDay {
        CalendarDay(now, timeZone: timeZone)
    }

    var string: String { String(format: "%04d-%02d-%02d", year, month, day) }
    var description: String { string }

    /// Bu günün verilen saat dilimindeki başlangıç anı.
    func date(timeZone: TimeZone = .current) -> Date {
        Self.gregorian(timeZone).date(from: DateComponents(year: year, month: month, day: day))!
    }

    /// Gün aritmetiği UTC'de: yaz saati geçişinde 23 ya da 25 saatlik günler sonucu etkilemesin.
    func adding(days: Int) -> CalendarDay {
        let utc = Self.gregorian(Self.utc)
        let start = utc.date(from: DateComponents(year: year, month: month, day: day))!
        return CalendarDay(utc.date(byAdding: .day, value: days, to: start)!, timeZone: Self.utc)
    }

    /// Bu günden `other`a kaç gün var (other önceyse negatif).
    func days(to other: CalendarDay) -> Int {
        let utc = Self.gregorian(Self.utc)
        return utc.dateComponents([.day], from: date(timeZone: Self.utc), to: other.date(timeZone: Self.utc)).day!
    }

    /// 1970-01-01'den bu yana gün sayısı.
    // NEDEN takvimsiz hesap? Seri hesabı yüzlerce günü dolaşıyor; her gün için Calendar kurmak
    // widget'ın sınırlı süresinde pahalı. Miladi takvimin sabit kuralıyla birebir aynı sonuç.
    var dayNumber: Int {
        // Howard Hinnant, days_from_civil.
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yearOfEra = y - era * 400
        let shiftedMonth = month > 2 ? month - 3 : month + 9
        let dayOfYear = (153 * shiftedMonth + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    /// 1 = pazar ... 7 = cumartesi (Calendar ile aynı numaralama).
    var weekday: Int {
        Self.gregorian(Self.utc).component(.weekday, from: date(timeZone: Self.utc))
    }

    static func < (lhs: CalendarDay, rhs: CalendarDay) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    // Codable: metin olarak; saklanan biçimle aynı.
    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        guard let value = CalendarDay(string: raw) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid day \(raw)")
        }
        self = value
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(string)
    }

    private static let utc = TimeZone(identifier: "UTC")!

    private static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
