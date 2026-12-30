//
//  KilimShareImage.swift
//  HabitKit
//

import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// Biten bir haftanın paylaşılan görseli: hikâye boyutu (1080 × 1920).
// NEDEN sadece KilimWeek? Görsel alışkanlıklara hiç erişemesin; adlar kazara bile görünmesin.
struct KilimShareImage: Transferable {
    static let pixelSize = CGSize(width: 1080, height: 1920)
    static let scale: CGFloat = 3

    let week: KilimWeek

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { image in
            guard let data = await image.pngData() else { throw CocoaError(.fileWriteUnknown) }
            return data
        }
        .suggestedFileName { "Kilim-\($0.week.weekStart.string).png" }
    }

    @MainActor
    func render() -> UIImage? {
        let renderer = ImageRenderer(content: KilimStoryView(week: week)
            .frame(width: Self.pixelSize.width / Self.scale, height: Self.pixelSize.height / Self.scale))
        renderer.scale = Self.scale
        // Paylaşılan görsel her zaman aynı görünsün; cihazın koyu/açık moduna bağlı kalmasın.
        renderer.proposedSize = ProposedViewSize(width: Self.pixelSize.width / Self.scale, height: Self.pixelSize.height / Self.scale)
        return renderer.uiImage
    }

    /// Paylaşım penceresindeki küçük önizleme: aynı görsel, düşük çözünürlükte.
    @MainActor
    func preview() -> Image? {
        let renderer = ImageRenderer(content: KilimStoryView(week: week)
            .frame(width: Self.pixelSize.width / Self.scale, height: Self.pixelSize.height / Self.scale))
        renderer.scale = 1
        return renderer.uiImage.map { Image(uiImage: $0) }
    }

    @MainActor
    func pngData() -> Data? {
        render()?.pngData()
    }

    /// Görseldeki tarih aralığı, ör. "Dec 21 – 27, 2026".
    static func dateRange(for week: KilimWeek, locale: Locale = .current) -> String {
        let start = week.weekStart.date()
        let end = week.weekStart.adding(days: KilimPattern.rows - 1).date()
        return (start..<end).formatted(Date.IntervalFormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }
}

/// Paylaşılan görselin içeriği: "Kilim", desen ve tarih. Alışkanlık adı yok.
struct KilimStoryView: View {
    let week: KilimWeek

    var body: some View {
        VStack(spacing: 0) {
            Text("Kilim")
                .displayFont(.largeTitle)
                .padding(.top, 72)
            Spacer(minLength: 24)
            KilimGrid(week: week, unwovenOpacity: 0.2)
                .padding(.horizontal, 36)
            Spacer(minLength: 24)
            VStack(spacing: 6) {
                Text(week.pattern.name)
                    .displayFont(.title2)
                Text(KilimShareImage.dateRange(for: week))
                    .font(.headline)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .padding(.bottom, 72)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(hex: 0x15171C))
        .environment(\.colorScheme, .dark)
        .dynamicTypeSize(.large)
    }
}
