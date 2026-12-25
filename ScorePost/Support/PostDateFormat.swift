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

    /// The date: an own pattern wins over the style. Month and weekday names follow the language.
    static func dateString(_ date: Date, style: PostDateStyle, pattern own: String?, language: PostDateLanguage) -> String {
        let custom: String = (own ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let text: String = formatter(custom, locale: language.localeID).string(from: date)
            if !text.isEmpty { return text }
        }
        return dateString(date, style: style, language: language)
    }

    /// The time: an own pattern wins over the style.
    static func timeString(_ date: Date, style: PostTimeStyle, pattern own: String?, language: PostDateLanguage) -> String {
        let custom: String = (own ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty {
            let text: String = formatter(custom, locale: language.localeID).string(from: date)
            if !text.isEmpty { return text }
        }
        return timeString(date, style: style)
    }

    static func dateString(_ date: Date, style: PostDateStyle, language: PostDateLanguage = .en) -> String {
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
            case .dayMonthYear : pattern = "dd MMMM yyyy"
            case .monthDayYear : pattern = "MMMM d, yyyy"
        }
        return formatter(pattern, locale: language.localeID).string(from: date)
    }

    static func timeString(_ date: Date, style: PostTimeStyle) -> String {
        switch style {
            case .h24 : return formatter("HH:mm", locale: "en_US").string(from: date)
            case .h12 : return formatter("h:mm a", locale: "en_US").string(from: date)
        }
    }
}
