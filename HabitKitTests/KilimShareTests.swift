//
//  KilimShareTests.swift
//  HabitKitTests
//

import Foundation
import Testing
import UIKit
@testable import HabitKit

@MainActor
@Suite("Kilim share")
struct KilimShareTests {
    let week = KilimWeek(weekStart: CalendarDay(year: 2026, month: 12, day: 21), patternID: "star", rows: [9, 9, 9, 9, 6, 9, 9])

    @Test("The image is story sized: 1080 × 1920")
    func storySize() throws {
        let image = try #require(KilimShareImage(week: week).render())
        #expect(image.size.width * image.scale == 1080)
        #expect(image.size.height * image.scale == 1920)
        let data = try #require(KilimShareImage(week: week).pngData())
        #expect(UIImage(data: data) != nil)
    }

    @Test("The caption is the week's date range")
    func dateRange() {
        let range = KilimShareImage.dateRange(for: week, locale: Locale(identifier: "en_US"))
        #expect(range.contains("Dec") && range.contains("21") && range.contains("27") && range.contains("2026"), "\(range)")
    }
}
