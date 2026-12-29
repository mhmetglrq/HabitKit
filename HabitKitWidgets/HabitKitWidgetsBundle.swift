//
//  HabitKitWidgetsBundle.swift
//  HabitKitWidgets
//
//  Created by Mehmet Güler on 28.12.2026.
//

import WidgetKit
import SwiftUI

@main
struct HabitKitWidgetsBundle: WidgetBundle {
    var body: some Widget {
        SingleHabitWidget()
        HabitListWidget()
        HabitCardWidget()
    }
}
