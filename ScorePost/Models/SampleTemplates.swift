//
//  SampleTemplates.swift
//  ScorePost
//
//  Built-in templates and the layout engine. Logos and scores are always placed inside a
//  "content box" (a rectangle of the canvas), either as one row (horizontal) or as a column
//  (vertical, left or right). The built-in templates use a default box per format; an
//  imported overlay brings its own box.
//

import Foundation
import CoreGraphics


enum SampleTemplates {
    static let halftimeID = UUID(uuidString: "6D1B1D52-0001-4A5E-9B1A-5C0A5E5C0001")!
    static let finalID    = UUID(uuidString: "6D1B1D52-0002-4A5E-9B1A-5C0A5E5C0002")!
    static let gameDayID  = UUID(uuidString: "6D1B1D52-0003-4A5E-9B1A-5C0A5E5C0003")!

    /// Stable slot ids. The layout is recomputed whenever the project changes; random ids
    /// would make SwiftUI rebuild every slot view on every pinch/drag frame.
    private static let slotIDs: [SlotKind: UUID] = Dictionary(uniqueKeysWithValues: SlotKind.allCases.map { ($0, UUID()) })

    static var halftime: Template {
        Template(id: halftimeID, name: "Halftime", kind: .halftime, defaultTitle: "HALFTIME",
                 variants: CanvasFormat.allCases.map { TemplateVariant(format: $0, mask: .generated, slots: scoreSlots($0)) })
    }

    static var final: Template {
        Template(id: finalID, name: "Final", kind: .final, defaultTitle: "FINAL",
                 variants: CanvasFormat.allCases.map { TemplateVariant(format: $0, mask: .generated, slots: scoreSlots($0)) })
    }

    static var gameDay: Template {
        Template(id: gameDayID, name: "Game Day", kind: .gameDay, defaultTitle: "GAME DAY",
                 variants: CanvasFormat.allCases.map { TemplateVariant(format: $0, mask: .generated, slots: gameDaySlots($0)) })
    }

    static var all: [Template] { [halftime, final, gameDay] }


    // MARK: - Layouts

    private static func slot(_ kind: SlotKind, _ rect: CGRect, in size: CGSize, style: SlotStyle = SlotStyle()) -> Slot {
        Slot(id: slotIDs[kind] ?? UUID(), kind: kind, rect: NormalizedRect(px: rect, in: size), style: style)
    }

    /// The sponsor logo: a corner that the score layout leaves free (the user can drag it anywhere).
    /// `scale` is the width as a fraction of the canvas width; a very tall logo is limited in height.
    static func sponsorSlot(_ f: CanvasFormat, orientation: LayoutOrientation, isGameDay: Bool,
                            aspect: Double, scale: Double, second: Bool = false) -> Slot {
        let size   = f.size
        let margin = size.width * 0.04
        let ratio  = CGFloat(max(aspect, 0.05))
        var w      = size.width * CGFloat(scale)
        var h      = w / ratio
        let maxH   = size.height * 0.35
        if h > maxH { h = maxH; w = h * ratio }

        let atTop   : Bool
        let atRight : Bool
        if isGameDay {
            atTop = true;  atRight = true
        } else {
            switch orientation {
                case .horizontal      : atTop = true;  atRight = true
                case .horizontalTop   : atTop = false; atRight = true
                case .verticalLeft    : atTop = true;  atRight = true
                case .verticalRight   : atTop = true;  atRight = false
            }
        }
        // The second sponsor takes the free corner on the other side (beside the first one, or above/below it)
        var right: Bool = atRight
        var top  : Bool = atTop
        if second {
            if isGameDay || orientation.isHorizontal { right = !atRight } else { top = !atTop }
        }
        let x = right ? size.width  - margin - w : margin
        let y = top   ? margin : size.height - margin - h
        return slot(second ? .sponsor2 : .sponsor, CGRect(x: x, y: y, width: w, height: h), in: size)
    }

    /// Default content box of the built-in layouts.
    nonisolated static func defaultBox(_ f: CanvasFormat, orientation: LayoutOrientation, stacked: Bool = false) -> NormalizedRect {
        let size = f.size
        let W    = size.width
        let H    = size.height
        switch orientation {
            case .horizontal:
                let band = bandMetrics(f, atTop: false, stacked: stacked)
                let rect = CGRect(x: W * 0.06, y: band.top + band.height * 0.10, width: W * 0.88, height: band.height * 0.90)
                return NormalizedRect(px: rect, in: size)
            case .horizontalTop:
                let band = bandMetrics(f, atTop: true, stacked: stacked)
                let rect = CGRect(x: W * 0.06, y: band.top, width: W * 0.88, height: band.height * 0.90)
                return NormalizedRect(px: rect, in: size)
            case .verticalLeft:
                return NormalizedRect(px: CGRect(x: W * 0.04, y: H * 0.12, width: W * 0.26, height: H * 0.76), in: size)
            case .verticalRight:
                return NormalizedRect(px: CGRect(x: W * 0.70, y: H * 0.12, width: W * 0.26, height: H * 0.76), in: size)
        }
    }

    private nonisolated static func bandMetrics(_ f: CanvasFormat, atTop: Bool, stacked: Bool = false) -> (top: CGFloat, height: CGFloat) {
        let W = f.size.width
        let H = f.size.height
        // Logos above the scores need a taller band than a single row
        let bandH = stacked ? min(H * 0.42, W * 0.52) : min(H * 0.30, W * 0.38)
        return (atTop ? H * 0.04 : H - bandH - H * 0.04, bandH)
    }

    /// Logos and scores of a halftime/final post.
    /// - box: area to use (an imported overlay brings its own); nil = built-in default.
    /// The title is placed next to the scores; it can be switched off when the overlay already carries the text.
    static func scoreSlots(_ f: CanvasFormat, orientation: LayoutOrientation = .horizontal, box: NormalizedRect? = nil,
                           options: LayoutOptions = LayoutOptions()) -> [Slot] {
        let size = f.size
        let b    = (box ?? defaultBox(f, orientation: orientation, stacked: options.logosAbove && options.logos != nil)).rect(in: size)

        let stacked = orientation.isHorizontal && options.logosAbove && options.logos != nil
        var slots = stacked ? stackedSlots(in: b, size: size, options: options)
                            : orientation.isHorizontal ? horizontalSlots(in: b, size: size, options: options)
                                                       : verticalSlots(in: b, size: size, options: options)

        if options.showTitle, let score = slots.first(where: { $0.kind == .homeScore }) {
            var style  = SlotStyle()
            style.fontScale = 0.85
            style.strokeHex = nil

            // Built-in layouts use the page margins, an imported overlay's box its own width
            let margin = size.width * 0.06
            var x = box == nil ? margin : b.minX
            var w = box == nil ? size.width - 2 * margin : b.width
            var titleH = size.height * 0.05
            let y: CGFloat

            switch orientation {
                case .horizontal:
                    // Right above the digits
                    titleH = min(size.height * 0.06, bandMetrics(f, atTop: false, stacked: stacked).height * 0.30)
                    let sr = score.rect.rect(in: size)
                    if stacked, let logo = slots.first(where: { $0.kind == .homeLogo }) {
                        y = logo.rect.rect(in: size).minY - size.width * 0.012 - titleH       // above the logos
                    } else {
                        y = sr.minY + sr.height * 0.12 - size.width * 0.006 - titleH
                    }
                case .horizontalTop:
                    // Right below the digits
                    titleH = min(size.height * 0.06, bandMetrics(f, atTop: true, stacked: stacked).height * 0.30)
                    let sr = score.rect.rect(in: size)
                    y = sr.maxY - sr.height * 0.12 + size.width * 0.006
                case .verticalLeft, .verticalRight:
                    // Above the column
                    x = b.minX
                    w = b.width
                    y = max(0, b.minY - titleH - size.height * 0.005)
            }
            slots.insert(slot(.title, CGRect(x: x, y: y, width: w, height: titleH), in: size, style: style), at: 0)
        }
        return slots
    }

    /// One row: [home logo] [home score] [away score] [away logo]. Without logos the scores use the whole width.
    private static func horizontalSlots(in b: CGRect, size: CGSize, options: LayoutOptions) -> [Slot] {
        var logo   : CGFloat = 0
        var gap    : CGFloat = 0                     // air between logo and score
        if let preset = options.logos {
            logo = min(b.height * CGFloat(preset.rowHeight), b.width * CGFloat(preset.rowWidth))
            gap  = b.width * 0.05
        }
        let sepGap : CGFloat = options.separator ? b.width * 0.03 : 0
        let free   : CGFloat = b.width - 2 * logo - 2 * gap - sepGap
        let scoreW : CGFloat = max(1, free / 2)
        let scoreH = b.height * 0.89
        let cy     = b.midY

        var slots: [Slot] = []
        if options.logos != nil {
            slots.append(slot(.homeLogo, CGRect(x: b.minX, y: cy - logo / 2, width: logo, height: logo), in: size))
        }
        slots.append(slot(.homeScore, CGRect(x: b.minX + logo + gap, y: cy - scoreH / 2, width: scoreW, height: scoreH), in: size))
        slots.append(slot(.awayScore, CGRect(x: b.maxX - logo - gap - scoreW, y: cy - scoreH / 2, width: scoreW, height: scoreH), in: size))
        if options.logos != nil {
            slots.append(slot(.awayLogo, CGRect(x: b.maxX - logo, y: cy - logo / 2, width: logo, height: logo), in: size))
        }
        if options.separator {
            let t = max(2, size.width * 0.004)
            slots.append(slot(.separator, CGRect(x: b.midX - t / 2, y: cy - scoreH * 0.30, width: t, height: scoreH * 0.60),
                              in: size, style: separatorStyle))
        }
        return slots
    }

    /// Two columns: team logo on top, that team's score below it, "vs" between the scores.
    private static func stackedSlots(in b: CGRect, size: CGSize, options: LayoutOptions) -> [Slot] {
        let preset = options.logos ?? .medium
        let vsW    = b.width * 0.12                               // middle strip for "vs"
        let colW   = (b.width - vsW) / 2
        let gap    = b.height * 0.04
        let logo   = min(b.height * 0.40 * CGFloat(preset.columnScale), colW * 0.80)
        let scoreH = max(1, b.height - logo - gap)
        let homeX  = b.minX
        let awayX  = b.maxX - colW
        let scoreY = b.minY + logo + gap

        var vs = SlotStyle()
        vs.fontScale = 0.85

        var slots: [Slot] = []
        slots.append(slot(.homeLogo,  CGRect(x: homeX + (colW - logo) / 2, y: b.minY, width: logo, height: logo), in: size))
        slots.append(slot(.homeScore, CGRect(x: homeX, y: scoreY, width: colW, height: scoreH), in: size))
        slots.append(slot(.awayScore, CGRect(x: awayX, y: scoreY, width: colW, height: scoreH), in: size))
        slots.append(slot(.awayLogo,  CGRect(x: awayX + (colW - logo) / 2, y: b.minY, width: logo, height: logo), in: size))
        if options.separator {
            slots.append(slot(.versus, CGRect(x: b.midX - vsW / 2, y: scoreY + scoreH * 0.30, width: vsW, height: scoreH * 0.40),
                              in: size, style: vs))
        }
        return slots
    }

    private static var separatorStyle: SlotStyle {
        var style       = SlotStyle()
        style.strokeHex = nil
        return style
    }

    /// One column: home logo, home score, away score, away logo (same order as the horizontal row).
    private static func verticalSlots(in b: CGRect, size: CGSize, options: LayoutOptions) -> [Slot] {
        let gap : CGFloat = b.height * 0.03       // air between the items
        var logo  : CGFloat = 0
        var gaps  : CGFloat = 1
        if let preset = options.logos {
            logo = min(b.width * 0.78, b.height * 0.20 * CGFloat(preset.columnScale))
            gaps = 3
        }
        let free   : CGFloat = b.height - 2 * logo - gaps * gap
        let scoreH : CGFloat = max(1, free / 2)

        var slots: [Slot] = []
        var y = b.minY
        if options.logos != nil {
            slots.append(slot(.homeLogo, CGRect(x: b.midX - logo / 2, y: y, width: logo, height: logo), in: size))
            y += logo + gap
        }
        slots.append(slot(.homeScore, CGRect(x: b.minX, y: y, width: b.width, height: scoreH), in: size))
        let homeScoreBottom = y + scoreH
        y += scoreH + gap
        slots.append(slot(.awayScore, CGRect(x: b.minX, y: y, width: b.width, height: scoreH), in: size))
        y += scoreH + gap
        if options.logos != nil {
            slots.append(slot(.awayLogo, CGRect(x: b.midX - logo / 2, y: y, width: logo, height: logo), in: size))
        }
        if options.separator {
            let t = max(2, size.width * 0.004)
            slots.append(slot(.separator, CGRect(x: b.minX + b.width * 0.20, y: homeScoreBottom + gap / 2 - t / 2,
                                                 width: b.width * 0.60, height: t), in: size, style: separatorStyle))
        }
        return slots
    }

    /// Title on top, two logos with "vs" in between (side by side or stacked), date/time and address below.
    /// Without logos (and without "vs") the date and address move up into the free space.
    static func gameDaySlots(_ f: CanvasFormat, vertical: Bool = false, options: LayoutOptions = LayoutOptions()) -> [Slot] {
        let size      = f.size
        let W         = size.width
        let H         = size.height
        let margin    = W * 0.06
        let landscape = f == .landscape || f == .wide16x9
        let dateH     = H * (landscape ? 0.06 : 0.05)     // one row; date and time are two rows
        let blockH    = 2 * dateH
        let addrH     = H * (landscape ? 0.05 : 0.045)

        var plain        = SlotStyle()
        plain.strokeHex  = nil
        var versus       = SlotStyle()
        versus.fontScale = 0.85

        var slots: [Slot] = []

        if !vertical {
            let preset = options.logos ?? .medium
            let logo   : CGFloat = min(W * CGFloat(preset.gameDayWidth), H * CGFloat(preset.gameDayHeight))
            let gap    : CGFloat = W * CGFloat(preset.gameDayGap)   // room for the "vs" between the logos
            let titleH = H * (landscape ? 0.18 : 0.11)
            let titleY = H * 0.08
            let logoY  = H * 0.33
            var dateY  = logoY + logo + H * 0.05
            if options.logos == nil { dateY = logoY + logo / 2 - blockH / 2 }
            let nameH  : CGFloat = options.logos != nil && options.names == .below ? logo * 0.30 : 0
            dateY += nameH
            let addrY  = dateY + blockH + H * 0.012

            if options.showTitle {
                slots.append(slot(.title, CGRect(x: margin, y: titleY, width: W - 2 * margin, height: titleH), in: size))
            }
            if options.logos != nil {
                slots.append(slot(.homeLogo, CGRect(x: W / 2 - gap / 2 - logo, y: logoY, width: logo, height: logo), in: size))
                if options.showVersus {
                    slots.append(slot(.versus, CGRect(x: W / 2 - gap / 2, y: logoY + logo * 0.30, width: gap, height: logo * 0.40), in: size, style: versus))
                }
                slots.append(slot(.awayLogo, CGRect(x: W / 2 + gap / 2, y: logoY, width: logo, height: logo), in: size))
                if options.names != .off {
                    // Wider than the logo, so a long name has room; the text shrinks to fit
                    let nameW : CGFloat = min(logo * 1.5, W / 2 - margin)
                    let nameBox: CGFloat = logo * 0.30
                    let nameY : CGFloat = options.names == .below ? logoY + logo + logo * 0.02 : logoY - nameBox - logo * 0.02
                    slots.append(slot(.homeName, CGRect(x: W / 2 - gap / 2 - logo / 2 - nameW / 2, y: nameY, width: nameW, height: nameBox), in: size, style: plain))
                    slots.append(slot(.awayName, CGRect(x: W / 2 + gap / 2 + logo / 2 - nameW / 2, y: nameY, width: nameW, height: nameBox), in: size, style: plain))
                }
            }
            if options.showDateTime {
                slots.append(slot(.dateTime, CGRect(x: margin, y: dateY, width: W - 2 * margin, height: dateH), in: size, style: plain))
                slots.append(slot(.time,     CGRect(x: margin, y: dateY + dateH, width: W - 2 * margin, height: dateH), in: size, style: plain))
            }
            if options.showAddress {
                slots.append(slot(.address,  CGRect(x: margin, y: addrY, width: W - 2 * margin, height: addrH), in: size, style: plain))
            }
            slots.append(contentsOf: extraSlots(options.extras, size: size, titleY: titleY, titleH: titleH, belowY: addrY + addrH, style: plain))
            return slots
        }

        // Stacked: home logo, "vs", away logo in one column
        let preset = options.logos ?? .medium
        let titleY = H * 0.05
        let titleH = H * (landscape ? 0.16 : 0.09)
        let top    = titleY + titleH + H * 0.025
        let g      = H * 0.015
        let room   : CGFloat = (H * 0.78 - top - 2 * g) / 2.4
        let logo   : CGFloat = min(W * CGFloat(preset.gameDayWidth), room)
        let vsH    = logo * 0.40
        let colH   = 2 * logo + vsH + 2 * g
        var dateY  = top + colH + H * 0.03
        if options.logos == nil { dateY = top + colH / 2 - blockH / 2 }
        let addrY  = dateY + blockH + H * 0.012
        let x      = W / 2 - logo / 2

        if options.showTitle {
            slots.append(slot(.title, CGRect(x: margin, y: titleY, width: W - 2 * margin, height: titleH), in: size))
        }
        if options.logos != nil {
            slots.append(slot(.homeLogo, CGRect(x: x, y: top, width: logo, height: logo), in: size))
            if options.showVersus {
                slots.append(slot(.versus, CGRect(x: x, y: top + logo + g, width: logo, height: vsH), in: size, style: versus))
            }
            slots.append(slot(.awayLogo, CGRect(x: x, y: top + logo + g + vsH + g, width: logo, height: logo), in: size))
        }
        if options.showDateTime {
            slots.append(slot(.dateTime, CGRect(x: margin, y: dateY, width: W - 2 * margin, height: dateH), in: size, style: plain))
            slots.append(slot(.time,     CGRect(x: margin, y: dateY + dateH, width: W - 2 * margin, height: dateH), in: size, style: plain))
        }
        if options.showAddress {
            slots.append(slot(.address,  CGRect(x: margin, y: addrY, width: W - 2 * margin, height: addrH), in: size, style: plain))
        }
        slots.append(contentsOf: extraSlots(options.extras, size: size, titleY: titleY, titleH: titleH, belowY: addrY + addrH, style: plain))
        return slots
    }

    /// The free text lines of a game day post: a header above the title, a subtitle under it, a line under the
    /// address and a footer at the bottom. The user moves them wherever they belong.
    private static func extraSlots(_ on: [Bool], size: CGSize, titleY: CGFloat, titleH: CGFloat, belowY: CGFloat, style: SlotStyle) -> [Slot] {
        let W      : CGFloat = size.width
        let H      : CGFloat = size.height
        let margin : CGFloat = W * 0.06
        let lineH  : CGFloat = H * 0.04
        let frames : [CGRect] = [
            CGRect(x: margin, y: H * 0.022,                 width: W - 2 * margin, height: lineH),
            CGRect(x: margin, y: titleY + titleH + H * 0.004, width: W - 2 * margin, height: lineH),
            CGRect(x: margin, y: min(belowY + H * 0.01, H * 0.90), width: W - 2 * margin, height: lineH),
            CGRect(x: margin, y: H * 0.93,                  width: W - 2 * margin, height: lineH)
        ]
        let kinds: [SlotKind] = [.text1, .text2, .text3, .text4]
        var result: [Slot] = []
        for index in 0..<4 where index < on.count && on[index] {
            result.append(slot(kinds[index], frames[index], in: size, style: style))
        }
        return result
    }
}
