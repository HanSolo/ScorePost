//
//  Team.swift
//  ScorePost
//
//  Persisted with SwiftData. All properties have defaults and there are no unique
//  constraints, so the model stays compatible with CloudKit sync later.
//

import Foundation
import SwiftData


@Model
final class Team {
    var id            : UUID   = UUID()
    var name          : String = ""
    var city          : String = ""
    /// File name inside Application Support/Logos (normalized square PNG).
    var logoFileName  : String = ""
    var createdAt     : Date   = Date()
    /// The league this team belongs to. nil only for teams from before leagues existed;
    /// LeagueBootstrap assigns those to the first league.
    var leagueID      : UUID?  = nil

    init(name: String, city: String = "", logoFileName: String, leagueID: UUID? = LeagueScope.current) {
        self.name         = name
        self.city         = city
        self.logoFileName = logoFileName
        self.leagueID     = leagueID
    }
}


/// Plain value copy of a team that the editor works with. Avoids holding on to a
/// SwiftData object that might get deleted while it is still selected.
struct TeamRef: Hashable, Identifiable {
    let id           : UUID
    let name         : String
    let city         : String
    let logoFileName : String

    init(_ team: Team) {
        self.id           = team.id
        self.name         = team.name
        self.city         = team.city
        self.logoFileName = team.logoFileName
    }
}
