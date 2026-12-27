//
//  HabitKitApp.swift
//  HabitKit
//
//  Created by Mehmet Güler on 12.11.2026.
//

import SwiftUI

@main
struct HabitKitApp: App {

    // NEDEN? UI testleri her seferinde boş bir store ile başlasın ve kullanıcının
    // simülatördeki gerçek verisine dokunmasın.
    private let container = AppContainer(
        inMemory: ProcessInfo.processInfo.arguments.contains("-ui-testing")
    )

    var body: some Scene {
        WindowGroup {
            HabitListView(viewModel: container.viewModelFactory.makeHabitListViewModel())
                .environment(container.viewModelFactory)
        }
    }
}
