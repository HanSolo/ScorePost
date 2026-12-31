//
//  GameDayStyle.swift
//  ScorePost
//
//  The extra design options of the Game Day post: a style per text (color, plate behind it, letter spacing,
//  shadow, icon, lines at the sides), team names, a free "vs" text, free text lines and the date formats.
//  All of it is stored per home team inside GameDaySetup, and all fields are optional so older saved data
//  still decodes.
//

import Foundation


/// How one text of the post looks. Every field is optional: nil = the default of that text.
struct ItemStyle: Codable, Hashable {
    /// Text color. nil = the shared text color.
    var fillHex        : String?
    /// Title only: color of the last word ("GAME DAY" with a gold "DAY"), and whether that word is an outline.
    var fill2Hex       : String?
    var outline2       : Bool?
    /// Plate (a filled shape) behind the text. nil = none.
    var plateHex       : String?
    var plateBorderHex : String?
    var plateOpacity   : Double?
    /// Slant of the plate as a fraction of its height (0 = rectangle).
    var skew           : Double?
    /// Rounded ends (a pill; round for a short text such as "VS").
    var pill           : Bool?
    /// The plate spans the whole width of the text frame instead of hugging the text.
    var plateWide      : Bool?
    /// Letter spacing as a fraction of the font size.
    var tracking       : Double?
    var uppercase      : Bool?
    var shadow         : Bool?
    /// SF Symbol drawn before the text ("calendar", "clock", "mappin.and.ellipse").
    var icon           : String?
    /// Own icons only: keep the colors of the image instead of taking the text color.
    var iconOriginal   : Bool?
    /// The icon stands behind the text instead of in front of it.
    var iconAfter      : Bool?
    /// Thin lines left and right of the text.
    var rules          : Bool?
    /// Own size on top of the shared sizes.
    var scale          : Double?
    /// Own font (PostScript name, empty = system font), outline instead of fill, and border. nil = the shared settings.
    var fontName       : String?
    var outlined       : Bool?
    /// Border (dark edge around filled letters): nil = shared setting, true = on, false = off; own color.
    var border         : Bool?
    var strokeHex      : String?
    /// Own border width as a multiple of the standard width. nil = the shared setting.
    var borderWidth    : Double?
    /// Rotation in quarter turns clockwise (1 = 90, 2 = 180, 3 = 270). nil = 0.
    var turns          : Int?
    /// Free rotation in degrees clockwise around the center of the frame. nil = 0.
    var angle          : Double?
    /// Glow (hex color; nil = none), its size, reach and strength; gradient amount in the letters (nil = plain fill).
    var glowHex        : String?
    var glowSize       : Double?
    var glowSpread     : Double?
    var glowOpacity    : Double?
    var gradient       : Double?
    /// Alignment in the frame ("left" or "right", nil = centered), text box (wrap into lines), width of the frame as a multiple.
    var align          : String?
    var wrap           : Bool?
    var boxWidth       : Double?

    /// true if the text can wrap into lines: spacing, capitals and shadow are fine, but not a plate, an icon,
    /// side lines or a differently colored last word (those need the extended drawing, which has one line).
    var canWrap: Bool {
        plateHex == nil && (icon ?? "").isEmpty && rules != true && fill2Hex == nil && outline2 != true
    }

    /// true if the text needs the extended drawing (plain texts keep the simple, proven drawing).
    var needsStyledRendering: Bool {
        plateHex != nil || (tracking ?? 0) > 0.001 || shadow == true || !(icon ?? "").isEmpty
            || rules == true || fill2Hex != nil || outline2 == true
    }
}


enum NameMode: String, CaseIterable, Identifiable {
    case off, below, above
    var id: String { rawValue }
    var title: String {
        switch self {
            case .off   : return "Off"
            case .below : return "Below"
            case .above : return "Above"
        }
    }
}


enum VersusMode: String, CaseIterable, Identifiable {
    case vs, at, symbol, custom
    var id: String { rawValue }
    var title: String {
        switch self {
            case .vs     : return "VS"
            case .at     : return "AT"
            case .symbol : return "@"
            case .custom : return "Custom"
        }
    }
}


enum PostDateStyle: String, CaseIterable, Identifiable {
    case numeric, short, usNumeric, usShort, dayFirstSlash, iso, long, longDayFirst, weekdayLong, weekdayShort
    case dayMonthYear, monthDayYear
    var id: String { rawValue }
    var title: String {
        switch self {
            case .numeric      : return "19.12.2026"
            case .short        : return "19.12."
            case .usNumeric    : return "12/19/2026"
            case .usShort      : return "12/19"
            case .dayFirstSlash: return "19/12/2026"
            case .iso          : return "2026-12-19"
            case .long         : return "December 19"
            case .longDayFirst : return "19 December"
            case .weekdayLong  : return "Saturday, December 19"
            case .weekdayShort : return "Sat, Dec 19"
            case .dayMonthYear : return "19 December 2026"
            case .monthDayYear : return "December 19, 2026"
        }
    }
}


/// Languages of the month and weekday names in the date.
enum PostDateLanguage: String, CaseIterable, Identifiable {
    case en, de, nl, fr, es, it
    var id: String { rawValue }
    var title: String {
        switch self {
            case .en : return "English"
            case .de : return "German"
            case .nl : return "Dutch"
            case .fr : return "French"
            case .es : return "Spanish"
            case .it : return "Italian"
        }
    }
    var localeID: String {
        switch self {
            case .en : return "en_US"
            case .de : return "de_DE"
            case .nl : return "nl_NL"
            case .fr : return "fr_FR"
            case .es : return "es_ES"
            case .it : return "it_IT"
        }
    }
}


enum PostTimeStyle: String, CaseIterable, Identifiable {
    case h24, h12
    var id: String { rawValue }
    var title: String {
        switch self {
            case .h24    : return "19:30"
            case .h12    : return "7:30 PM"
        }
    }
}


/// Ready-made designs for the Game Day post. They only set the options of the Game Day tab, so everything
/// can be changed afterwards.
enum StarterLook: String, CaseIterable, Identifiable {
    case plates, clean, twoTone
    var id: String { rawValue }
    var title: String {
        switch self {
            case .plates  : return "Plates"
            case .clean   : return "Clean"
            case .twoTone : return "Two-tone"
        }
    }
    var detail: String {
        switch self {
            case .plates  : return "Team names and times on slanted plates"
            case .clean   : return "Icons, spaced capitals, thin lines"
            case .twoTone : return "Outlined title word, accent color"
        }
    }
}


/// The keys of the texts that have an ItemStyle.
enum ItemKey {
    static let title   = "title"
    static let date    = "date"
    static let time    = "time"
    static let address = "address"
    static let versus  = "versus"
    /// Logos, sponsors and scores only have a free rotation (and a glow for logos and sponsors).
    static let homeLogo  = "homeLogo"
    static let awayLogo  = "awayLogo"
    static let sponsor   = "sponsor"
    static let sponsor2  = "sponsor2"
    static let homeScore = "homeScore"
    static let awayScore = "awayScore"
    static let names   = "names"
    /// Title of the player post (its own style, saved with the text settings, not per home team).
    static let playerTitle = "playerTitle"
    static func extra(_ index: Int) -> String { "text\(index)" }

    /// The style key of an item the user tapped in the preview (nil: that item has no text style).
    static func key(for target: MoveTarget) -> String? {
        switch target {
            case .title    : return title
            case .dateTime : return date
            case .time     : return time
            case .address  : return address
            case .text1    : return extra(1)
            case .text2    : return extra(2)
            case .text3    : return extra(3)
            case .text4    : return extra(4)
            case .text5    : return extra(5)
            default        : return nil
        }
    }

    /// Name shown in the style picker.
    static func label(_ key: String) -> String {
        switch key {
            case title, playerTitle : return "Title"
            case date    : return "Date"
            case time    : return "Time"
            case address : return "Address"
            case versus  : return "\"vs\""
            case names   : return "Team names"
            case extra(1) : return "Header"
            case extra(2) : return "Subtitle"
            case extra(3) : return "Extra line"
            case extra(4) : return "Footer"
            case extra(5) : return "Extra line 2"
            default      : return key
        }
    }
}
