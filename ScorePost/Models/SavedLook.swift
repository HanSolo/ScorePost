//
//  SavedLook.swift
//  ScorePost
//
//  A look the user saved under a name: the colors, sizes, overlay and positions of one kind of post
//  (halftime, final, game day, player). Texts, scores, photos, titles and sponsors are not part of it,
//  so a look can be put on any later game.
//

import Foundation


struct SavedLook: Codable, Identifiable, Equatable {
    var id      : UUID = UUID()
    var name    : String
    /// TemplateKind.rawValue of the post the look belongs to.
    var kind    : String
    var look    : KindLook
    /// Positions of halftime/final/player (keys of the position store that start with "<kind>|").
    var offsets : [String: SlotOffset] = [:]
    /// Game Day: the design of the texts, the arrangement of the logos and the positions of the home team (without texts).
    var setup   : GameDaySetup?
}


enum SavedLookStore {
    private static var key: String { LeagueScope.key("ScorePost.savedLooks") }

    static func load() -> [SavedLook] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([SavedLook].self, from: data) else { return [] }
        let list: [SavedLook] = decoded.map { (entry: SavedLook) -> SavedLook in
            var moved: SavedLook = entry
            moved.look = entry.look.migrated
            return moved
        }
        if list != decoded { save(list) }
        return list
    }

    static func save(_ list: [SavedLook]) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
