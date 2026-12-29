//
//  PlayerInfo.swift
//  ScorePost
//
//  Data of the "Player of the match" post: names, jersey number and up to six statistics.
//  Saved per league, so the labels (PTS, REB ...) are still there next time.
//

import Foundation


struct PlayerInfo: Codable, Equatable {
    var firstName : String   = ""
    var lastName  : String   = ""
    var number    : String   = ""
    /// How many statistics are shown (0...6).
    var statCount : Int      = 4
    var labels    : [String] = ["PTS", "REB", "AST", "EFF", "STL", "BLK"]
    var values    : [String] = ["", "", "", "", "", ""]

    func label(_ index: Int) -> String {
        index >= 0 && index < labels.count ? labels[index] : ""
    }

    func value(_ index: Int) -> String {
        index >= 0 && index < values.count ? values[index] : ""
    }

    mutating func setLabel(_ text: String, at index: Int) {
        guard index >= 0, index < 6 else { return }
        while labels.count < 6 { labels.append("") }
        labels[index] = text
    }

    mutating func setValue(_ text: String, at index: Int) {
        guard index >= 0, index < 6 else { return }
        while values.count < 6 { values.append("") }
        values[index] = text
    }

    /// The text a player slot shows.
    func text(for kind: SlotKind) -> String {
        if let i = kind.statValueIndex { return value(i) }
        if let i = kind.statLabelIndex { return label(i) }
        switch kind {
            case .firstName : return firstName
            case .lastName  : return lastName
            case .number    : return number
            default         : return ""
        }
    }
}


enum PlayerStore {
    private static var key: String { LeagueScope.key("ScorePost.player") }

    static func load() -> PlayerInfo {
        guard let data = UserDefaults.standard.data(forKey: key),
              let info = try? JSONDecoder().decode(PlayerInfo.self, from: data) else { return PlayerInfo() }
        return info
    }

    static func save(_ info: PlayerInfo) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(info) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
