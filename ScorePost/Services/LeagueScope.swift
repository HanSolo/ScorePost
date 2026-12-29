//
//  LeagueScope.swift
//  ScorePost
//
//  Everything the editor remembers is stored per league. LeagueScope knows the active league and
//  turns a storage key (or folder) into the one of that league:
//
//      "ScorePost.scores"  ->  "ScorePost.scores.<league id>"
//
//  LeagueBootstrap runs once at app start: it makes sure a league exists, hands the data from before
//  leagues existed (and all teams without a league) to the first one, and activates the last used league.
//

import Foundation
import SwiftData


enum LeagueScope {
    /// UserDefaults key of the active league id. Views can observe it with @AppStorage.
    static let activeKey = "ScorePost.activeLeagueID"

    /// Keys that hold the editor state of one league (each one with the league id as suffix).
    static let leagueKeys = ["ScorePost.scores", "ScorePost.looks", "ScorePost.textOffsets",
                             "ScorePost.gameDaySetups", "ScorePost.player", "ScorePost.homeTeamID", "ScorePost.awayTeamID"]

    /// true while a package is being imported: the editor must not write its (old) in-memory state to the
    /// stored settings, or it would overwrite the imported ones. The editor reloads after the import.
    static var storageFrozen: Bool = false

    /// The league the editor currently works in.
    private(set) static var current: UUID? = LeagueScope.storedID

    /// The league that was active when the app was last used.
    static var storedID: UUID? {
        UserDefaults.standard.string(forKey: activeKey).flatMap { UUID(uuidString: $0) }
    }

    static func setCurrent(_ id: UUID?) {
        current = id
        UserDefaults.standard.set(id?.uuidString, forKey: activeKey)
    }

    /// Storage key of the active league. Without a league (never the case after bootstrap) the plain key.
    static func key(_ base: String) -> String { key(base, league: current) }

    static func key(_ base: String, league: UUID?) -> String {
        league.map { "\(base).\($0.uuidString)" } ?? base
    }

    /// Folder (relative to Application Support) of the active league, e.g. "SessionPhotos/<league id>".
    static func folder(_ base: String) -> String {
        current.map { "\(base)/\($0.uuidString)" } ?? base
    }

    /// Removes all stored settings and the halftime/final photos of a league (when the league is deleted).
    /// Never call it for the active league.
    static func removeStorage(of league: UUID) {
        guard league != current else { return }
        for base in leagueKeys { UserDefaults.standard.removeObject(forKey: key(base, league: league)) }
        let folder = AppDirectories.subdirectory("SessionPhotos/\(league.uuidString)")
        try? FileManager.default.removeItem(at: folder)
    }
}


@MainActor
enum LeagueBootstrap {

    static func run(_ context: ModelContext) {
        let order   = [SortDescriptor(\League.sortOrder), SortDescriptor(\League.createdAt)]
        var leagues = (try? context.fetch(FetchDescriptor<League>(sortBy: order))) ?? []

        if leagues.isEmpty {
            let first = League(name: "Basketball", sortOrder: 0)
            context.insert(first)
            moveLegacyData(to: first.id)
            leagues = [first]
        }

        // Teams from before leagues existed belong to the first league
        if let first = leagues.first {
            let teams = (try? context.fetch(FetchDescriptor<Team>())) ?? []
            for team in teams where team.leagueID == nil { team.leagueID = first.id }
        }
        try? context.save()

        let active = leagues.first { $0.id == LeagueScope.storedID } ?? leagues[0]
        LeagueScope.setCurrent(active.id)
    }

    /// Copies the old, league-less settings to the keys of the first league and moves the halftime/final
    /// photos into its folder. The old settings are left in place as a backup (they are never read again).
    private static func moveLegacyData(to id: UUID) {
        let defaults = UserDefaults.standard
        for base in LeagueScope.leagueKeys {
            let scoped = LeagueScope.key(base, league: id)
            if let value = defaults.object(forKey: base), defaults.object(forKey: scoped) == nil {
                defaults.set(value, forKey: scoped)
            }
        }

        let fileManager = FileManager.default
        let root        = AppDirectories.subdirectory("SessionPhotos")
        let target      = AppDirectories.subdirectory("SessionPhotos/\(id.uuidString)")
        let files       = (try? fileManager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        for url in files where url.pathExtension == "jpg" || url.pathExtension == "json" {
            try? fileManager.moveItem(at: url, to: target.appendingPathComponent(url.lastPathComponent))
        }
    }
}
