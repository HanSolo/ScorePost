//
//  PostDateFormat.swift
//  ScorePost
//
//  Date and time on the game day post: fixed patterns, independent of the device language.
//    date: 07.12.2026        time: 19:30
//

import Foundation


enum PostDateFormat {
    static let date = make("dd.MM.yyyy")
    static let time = make("HH:mm")

    private static func make(_ pattern: String) -> DateFormatter {
        let formatter        = DateFormatter()
        formatter.locale     = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = pattern
        return formatter
    }
}
