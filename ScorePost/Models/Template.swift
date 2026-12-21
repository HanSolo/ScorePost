//
//  Template.swift
//  ScorePost
//
//  A template describes WHAT goes WHERE for each canvas format. It is pure data
//  (Codable), so user-made templates can later be stored/exported as JSON.
//

import Foundation
import CoreGraphics


/// Rectangle in 0...1 coordinates relative to the canvas, so the same slot
/// renders correctly at 1080 px or at 2160 px.
nonisolated struct NormalizedRect: Codable, Hashable {
    var x      : Double
    var y      : Double
    var width  : Double
    var height : Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }

    init(px rect: CGRect, in size: CGSize) {
        self.x      = rect.minX   / size.width
        self.y      = rect.minY   / size.height
        self.width  = rect.width  / size.width
        self.height = rect.height / size.height
    }

    func rect(in size: CGSize) -> CGRect {
        CGRect(x: x * size.width, y: y * size.height, width: width * size.width, height: height * size.height)
    }
}


enum SlotKind: String, Codable, CaseIterable {
    case homeLogo, awayLogo, homeScore, awayScore, title, dateTime, time, address, versus, separator, sponsor, sponsor2
    /// Game day: team names under or above the logos, and four free text lines.
    case homeName, awayName, text1, text2, text3, text4

    /// Key of the ItemStyle of this text (nil for items that have none).
    var styleKey: String? {
        switch self {
            case .title                 : return ItemKey.title
            case .dateTime              : return ItemKey.date
            case .time                  : return ItemKey.time
            case .address               : return ItemKey.address
            case .versus                : return ItemKey.versus
            case .homeName, .awayName   : return ItemKey.names
            case .text1                 : return ItemKey.extra(1)
            case .text2                 : return ItemKey.extra(2)
            case .text3                 : return ItemKey.extra(3)
            case .text4                 : return ItemKey.extra(4)
            default                     : return nil
        }
    }

    var isScore: Bool { self == .homeScore || self == .awayScore }
    var isLogo : Bool { self == .homeLogo  || self == .awayLogo  }
    /// What the user drags in the preview when this slot is touched. The logos and the "vs" of a
    /// game day post move together as one group (logos of halftime/final are part of the score layout).
    /// `freeLogos`: a game day post whose logos (and "vs") move on their own instead of as a group.
    func moveTarget(isGameDay: Bool, freeLogos: Bool = false) -> MoveTarget? {
        switch self {
            case .title    : return .title
            case .dateTime : return .dateTime
            case .time     : return .time
            case .address  : return .address
            case .homeLogo : return isGameDay && !freeLogos ? .logoGroup : .homeLogo
            case .awayLogo : return isGameDay && !freeLogos ? .logoGroup : .awayLogo
            case .versus   : return isGameDay && !freeLogos ? .logoGroup : .divider
            case .separator: return .divider
            case .homeScore: return .homeScore
            case .awayScore: return .awayScore
            case .sponsor  : return .sponsor
            case .sponsor2 : return .sponsor2
            case .homeName : return isGameDay && !freeLogos ? .logoGroup : .homeLogo
            case .awayName : return isGameDay && !freeLogos ? .logoGroup : .awayLogo
            case .text1    : return .text1
            case .text2    : return .text2
            case .text3    : return .text3
            case .text4    : return .text4
        }
    }
}


/// Three presets for the size of the team logos.
nonisolated enum LogoSize: String, Codable, CaseIterable, Identifiable {
    case small, medium, large

    var id: String { rawValue }

    private func pick(_ small: Double, _ medium: Double, _ large: Double) -> Double {
        switch self {
            case .small  : return small
            case .medium : return medium
            case .large  : return large
        }
    }

    var title: String {
        switch self {
            case .small  : return "Small"
            case .medium : return "Medium"
            case .large  : return "Large"
        }
    }

    /// Row layout (horizontal): logo = min(box height * h, box width * w)
    var rowHeight: Double { pick(0.50, 0.80, 1.00) }
    var rowWidth : Double { pick(0.12, 0.19, 0.24) }
    /// Column layout (vertical): multiplies the default logo height
    var columnScale: Double { pick(0.6, 1.0, 1.2) }
    /// Game day: logo edge as a fraction of the canvas width / height, and the room between the two logos
    var gameDayWidth : Double { pick(0.20, 0.30, 0.36) }
    var gameDayHeight: Double { pick(0.20, 0.30, 0.36) }
    var gameDayGap   : Double { pick(0.20, 0.20, 0.14) }
}


/// What the layout engine should put on the canvas.
nonisolated struct LayoutOptions {
    /// Thin line between the two scores.
    var separator : Bool      = false
    /// nil = no team logos.
    var logos     : LogoSize? = .medium
    /// Title text ("FINAL", "GAME DAY" ...). Only the built-in layouts have one.
    var showTitle : Bool      = true
    /// Game day: date/time rows and the address line.
    var showDateTime : Bool   = true
    var showAddress  : Bool   = true
    /// Halftime/final in a horizontal arrangement: each team's logo above its score (two columns),
    /// the separator becomes a "vs" between the columns. Needs logos.
    var logosAbove   : Bool   = false
    /// Game day: show the "vs" between the logos (off for logos that are placed freely, unless the user wants it).
    var showVersus   : Bool   = true
    /// Game day: team names under or above the logos (side by side logos only).
    var names        : NameMode = .off
    /// Game day: which of the four free text lines are shown.
    var extras       : [Bool]   = [false, false, false, false]
}


/// Something the user can move in the preview.
enum MoveTarget: String, Codable, CaseIterable, Identifiable {
    case title, dateTime, time, address, logoGroup, sponsor
    /// Halftime/final: an optional second sponsor logo.
    case sponsor2
    /// Game day: the four free text lines.
    case text1, text2, text3, text4
    /// Halftime/final: each logo and score, and the line or "vs" between the scores, move on their own.
    case homeLogo, awayLogo, homeScore, awayScore, divider
    var id: String { rawValue }

    /// Name shown on the selection chip.
    var label: String {
        switch self {
            case .title     : return "Title"
            case .dateTime  : return "Date"
            case .time      : return "Time"
            case .address   : return "Address"
            case .logoGroup : return "Logos"
            case .sponsor   : return "Sponsor"
            case .sponsor2  : return "2nd sponsor"
            case .text1     : return "Header"
            case .text2     : return "Subtitle"
            case .text3     : return "Extra line"
            case .text4     : return "Footer"
            case .homeLogo  : return "Home logo"
            case .awayLogo  : return "Away logo"
            case .homeScore : return "Home score"
            case .awayScore : return "Away score"
            case .divider   : return "Line / vs"
        }
    }
}


struct SlotStyle: Codable, Hashable {
    var fillHex     : String  = "#FFFFFF"
    var strokeHex   : String? = "#000000"
    /// Outline width as a fraction of the font size.
    var strokeWidth : Double  = 0.035
    /// Font size as a fraction of the slot height (text shrinks to fit the width).
    var fontScale   : Double  = 0.9
    /// Game day: extra look of this text (plate, spacing, icon ...). nil = none.
    var item        : ItemStyle?
    /// Score only: color of the box behind the digits. nil = no box.
    var boxHex      : String?
    /// Score only: draw the digits as an outline without fill (e.g. the losing score).
    var hollow      : Bool?
    /// Address only: show on two centered rows (the frame is twice as high, the font size stays).
    var twoLines    : Bool?
}


struct Slot: Codable, Identifiable, Hashable {
    var id    : UUID = UUID()
    var kind  : SlotKind
    var rect  : NormalizedRect
    var style : SlotStyle = SlotStyle()
}


enum MaskSource: Codable, Hashable {
    /// No mask layer.
    case none
    /// Drawn by the app from the slot layout (built-in templates).
    case generated
    /// PNG with transparency in Application Support/Masks (custom masks, later).
    case file(String)
}


struct TemplateVariant: Codable, Hashable {
    var format      : CanvasFormat
    var mask        : MaskSource
    var slots       : [Slot]
    /// Only used to draw the built-in (generated) mask in the right direction.
    var orientation : LayoutOrientation = .horizontal
    /// Strength of the dark gradient of the built-in overlay (0 = none, 1 = full). Only used by the generated mask.
    var dim         : Double = 1
    /// Color of the built-in overlay's gradient (hex). nil = black.
    var overlayHex  : String?

    /// Describes the slot geometry without the (random) slot ids. Used as cache key for generated masks.
    var layoutKey: String {
        slots.map { (slot: Slot) -> String in
            let r = slot.rect
            return "\(slot.kind.rawValue):" + String(format: "%.4f,%.4f,%.4f,%.4f", r.x, r.y, r.width, r.height)
                + (slot.style.boxHex == nil ? "" : "b")
        }.joined(separator: "|")
    }
}


enum TemplateKind: String, Codable {
    case halftime, final, gameDay
}


struct Template: Codable, Identifiable, Hashable {
    var id           : UUID
    var name         : String
    var kind         : TemplateKind
    var defaultTitle : String
    var variants     : [TemplateVariant]

    func variant(for format: CanvasFormat) -> TemplateVariant? {
        variants.first { $0.format == format }
    }

    var formats: [CanvasFormat] { variants.map(\.format) }
}
