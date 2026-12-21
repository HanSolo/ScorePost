//
//  ScorePostApp.swift
//  ScorePost
//

import SwiftUI
import SwiftData


@main
struct ScorePostApp: App {
    private let container: ModelContainer

    init() {
        // Imported fonts are registered per process, so do it on every launch.
        FontManager.shared.registerAll()

        do {
            container = try ModelContainer(for: Team.self, MaskItem.self, League.self, Sponsor.self, IconItem.self)
        } catch {
            fatalError("The data store could not be opened: \(error)")
        }
        // Must happen before the editor is created: it reads the settings of the active league.
        LeagueBootstrap.run(container.mainContext)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(container)
    }
}
