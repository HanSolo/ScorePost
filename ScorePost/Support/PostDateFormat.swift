//
//  PostDateFormat.swift
//  ScorePost
//
//  Date and time on the game day post: fixed patterns, independent of the device language.
//    default: 07.12.2026 and 19:30; other styles are chosen in the Game Day tab (English only).
//

import Foundation


enum PostDateFormat {
    static let date = make("dd.MM.yyyy", locale: "en_US_POSIX")
    static let time = make("HH:mm", locale: "en_US_POSIX")

    private static var cache: [String: DateFormatter] = [:]

    private static func make(_ pattern: String, locale: String) -> DateFormatter {
        let formatter        = DateFormatter()
        formatter.locale     = Locale(identifier: locale)
        formatter.dateFormat = pattern
        return formatter
    }

    private static func formatter(_ pattern: String, locale: String) -> DateFormatter {
        let key: String = pattern + "|" + locale
        if let hit = cache[key] { return hit }
        let created: DateFormatter = make(pattern, locale: locale)
        cache[key] = created
        return created
    }

    static func dateString(_ date: Date, style: PostDateStyle) -> String {
        let pattern: String
        switch style {
            case .numeric      : pattern = "dd.MM.yyyy"
            case .short        : pattern = "dd.MM."
            case .usNumeric    : pattern = "MM/dd/yyyy"
            case .usShort      : pattern = "MM/dd"
            case .dayFirstSlash: pattern = "dd/MM/yyyy"
            case .iso          : pattern = "yyyy-MM-dd"
            case .longDayFirst : pattern = "d MMMM"
            case .long         : pattern = "MMMM d"
            case .weekdayLong  : pattern = "EEEE, MMMM d"
            case .weekdayShort : pattern = "EEE, MMM d"
        }
        return formatter(pattern, locale: "en_US").string(from: date)
    }

    static func timeString(_ date: Date, style: PostTimeStyle) -> String {
        switch style {
            case .h24 : return formatter("HH:mm", locale: "en_US").string(from: date)
            case .h12 : return formatter("h:mm a", locale: "en_US").string(from: date)
        }
    }
}
