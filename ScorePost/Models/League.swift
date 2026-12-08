//
//  League.swift
//  ScorePost
//
//  A league (or sport, or any other group) the user makes posts for: NBA, WNBA, a college league,
//  volleyball ... Every league has its own teams and its own photos, scores, looks and positions.
//  The name is free text, nothing in the app depends on the sport.
//
//  All properties have defaults and there are no unique constraints (CloudKit compatible).
//

import Foundation
import SwiftData


@Model
final class League {
    var id           : UUID   = UUID()
    var name         : String = ""
    /// File name inside Application Support/Logos (square PNG). Empty = the app draws a monogram.
    var iconFileName : String = ""
    var sortOrder    : Int    = 0
    var createdAt    : Date   = Date()

    init(name: String, iconFileName: String = "", sortOrder: Int = 0) {
        self.name         = name
        self.iconFileName = iconFileName
        self.sortOrder    = sortOrder
    }
}
