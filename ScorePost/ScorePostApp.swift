//
//  ScorePostApp.swift
//  ScorePost
//

import SwiftUI
import SwiftData


@main
struct ScorePostApp: App {

    init() {
        // Imported fonts are registered per process, so do it on every launch.
        FontManager.shared.registerAll()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [Team.self, MaskItem.self])
    }
}
