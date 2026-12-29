//
//  TextLayoutStore.swift
//  ScorePost
//
//  Remembers where the user dragged texts and logos. Offsets are fractions of the canvas,
//  so they work at any export size. Stored per league (see LeagueScope).
//
//  - Halftime/final: key "<post kind>|<format>|<target>"      (TextLayoutStore)
//  - Game day:       per home team, because the layout is fitted to that team's photo (GameDaySetupStore)
//

import Foundation


struct SlotOffset: Codable, Hashable {
    var dx : Double = 0
    var dy : Double = 0
}


enum TextLayoutStore {
    private static var key: String { LeagueScope.key("ScorePost.textOffsets") }

    static func load() -> [String: SlotOffset] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let offsets = try? JSONDecoder().decode([String: SlotOffset].self, from: data) else { return [:] }
        return offsets
    }

    static func save(_ offsets: [String: SlotOffset]) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(offsets) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}


/// Everything of a game day post that belongs to one home team.
struct GameDaySetup: Codable, Equatable {
    /// Logos side by side (false) or stacked with the "vs" in between (true).
    var logosVertical : Bool                  = false
    /// Logos placed freely (each one on its own) instead of as a group. nil = grouped.
    var logosFree     : Bool?
    /// Free logos: show the "vs". nil = hidden.
    var freeVersus    : Bool?
    var address       : String                = ""
    /// Extra design options (see GameDayStyle.swift), all optional.
    var styles        : [String: ItemStyle]?
    /// The four free text lines and which of them are shown.
    var extraTexts    : [String]?
    var extraOn       : [Bool]?
    var namesMode     : String?
    var versusMode    : String?
    var versusCustom  : String?
    /// Replaces the formatted date / time when not empty ("TONIGHT").
    var dateText      : String?
    var timeText      : String?
    /// Key "<format>|<target>".
    var offsets       : [String: SlotOffset]  = [:]
}


/// The date and time of the Game Day post, remembered per league.
enum GameDayDateStore {
    private static var key: String { LeagueScope.key("ScorePost.gameDayDate") }

    static func load() -> Date? {
        guard UserDefaults.standard.object(forKey: key) != nil else { return nil }
        return Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: key))
    }

    static func save(_ date: Date) {
        guard !LeagueScope.storageFrozen else { return }
        UserDefaults.standard.set(date.timeIntervalSince1970, forKey: key)
    }
}


enum GameDaySetupStore {
    private static var key: String { LeagueScope.key("ScorePost.gameDaySetups") }

    /// Keyed by the home team id ("none" while no team is chosen).
    static func load() -> [String: GameDaySetup] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let setups = try? JSONDecoder().decode([String: GameDaySetup].self, from: data) else { return [:] }
        return setups
    }

    static func save(_ setups: [String: GameDaySetup]) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(setups) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
