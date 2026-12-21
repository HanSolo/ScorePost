//
//  IconCatalog.swift
//  ScorePost
//
//  The SF Symbols offered as icons, sorted by sport. A symbol that the installed system does not have is
//  left out when the list is built, so a wrong or too new name can never show an empty button.
//

import UIKit


enum IconCatalog {
    struct Group: Identifiable {
        let title   : String
        let symbols : [String]
        var id: String { title }
    }

    private static let definitions: [(String, [String])] = [
        ("Basketball",     ["basketball.fill", "basketball", "figure.basketball"]),
        ("Volleyball",     ["volleyball.fill", "volleyball", "figure.volleyball"]),
        ("Ice hockey",     ["hockey.puck.fill", "hockey.puck", "figure.hockey", "figure.skating"]),
        ("Soccer",         ["soccerball", "soccerball.inverse", "figure.soccer"]),
        ("Handball",       ["figure.handball", "sportscourt.fill"]),
        ("Football",       ["football.fill", "football", "figure.american.football"]),
        ("Rugby",          ["rugbyball.fill", "figure.rugby"]),
        ("Baseball",       ["baseball.fill", "baseball", "figure.baseball"]),
        ("Tennis",         ["tennisball.fill", "tennisball", "figure.tennis"]),
        ("Racket sports",  ["figure.badminton", "figure.table.tennis", "figure.squash", "figure.pickleball"]),
        ("Field sports",   ["figure.field.hockey", "figure.lacrosse", "figure.cricket", "cricket.ball.fill", "figure.golf"]),
        ("Water",          ["figure.waterpolo", "figure.pool.swim", "figure.rowing", "figure.water.fitness"]),
        ("Winter",         ["figure.skiing.downhill", "figure.snowboarding", "figure.curling", "snowflake"]),
        ("Combat and other", ["figure.boxing", "figure.martial.arts", "figure.fencing", "figure.archery", "figure.gymnastics",
                              "figure.climbing", "figure.run", "figure.outdoor.cycle"]),
        ("General",        ["trophy.fill", "trophy", "medal.fill", "crown.fill", "flag.checkered", "flame.fill", "bolt.fill",
                            "star.fill", "sparkles", "shield.fill", "whistle.fill", "stopwatch.fill", "megaphone.fill",
                            "ticket.fill", "person.3.fill", "heart.fill"]),
        ("Date, time, place", ["calendar", "clock", "mappin.and.ellipse", "mappin.circle.fill", "location.fill", "building.2.fill"])
    ]

    /// Only the symbols that exist on this system; empty groups are dropped.
    static let groups: [Group] = definitions.compactMap { (entry: (String, [String])) -> Group? in
        let available: [String] = entry.1.filter { (name: String) -> Bool in UIImage(systemName: name) != nil }
        return available.isEmpty ? nil : Group(title: entry.0, symbols: available)
    }
}
