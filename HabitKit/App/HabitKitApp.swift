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
    // Unit testlerin host'u da bu uygulama; testler kullanıcının store'unu açmasın ve
    // migration'ı tetiklemesin.
    private let container = AppContainer(
        inMemory: ProcessInfo.processInfo.arguments.contains("-ui-testing")
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    )

    var body: some Scene {
        WindowGroup {
            HabitListView(viewModel: container.viewModelFactory.makeHabitListViewModel())
                .environment(container.viewModelFactory)
        }
    }
}
