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

    init(name: String, city: String = "", logoFileName: String) {
        self.name         = name
        self.city         = city
        self.logoFileName = logoFileName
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
