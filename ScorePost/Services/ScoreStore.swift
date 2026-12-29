//
//  ScoreStore.swift
//  ScorePost
//
//  Keeps the halftime and final scores across app launches (UserDefaults).
//

import Foundation


struct ScorePair: Codable, Equatable {
    var home : Int = 0
    var away : Int = 0
}


enum ScoreStore {
    private static var key: String { LeagueScope.key("ScorePost.scores") }

    /// Keyed by TemplateKind.rawValue ("halftime", "final").
    static func load() -> [String: ScorePair] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let scores = try? JSONDecoder().decode([String: ScorePair].self, from: data) else { return [:] }
        return scores
    }

    static func save(_ scores: [String: ScorePair]) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(scores) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
