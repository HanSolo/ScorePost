//
//  EditorProject.swift
//  ScorePost
//
//  Everything the user is currently working on. CanvasView renders it,
//  both for the on-screen preview and for the export.
//
//  Per kind of post (halftime, final, game day) the project keeps:
//  - its own photo with its own zoom/pan (halftime/final: this session only; game day: per home team),
//  - its own score (halftime/final, saved across launches),
//  - its own overlay choice and layout orientation (saved across launches).
//

import SwiftUI
import Observation


struct PhotoState {
    var image     : UIImage
    var transform : PhotoTransform = PhotoTransform()
}


@MainActor @Observable
final class EditorProject {
    var template  : Template        = SampleTemplates.halftime
    var format    : CanvasFormat    = .portrait4x5
    var homeTeam  : TeamRef?
    var awayTeam  : TeamRef?
    /// Remembered (per league) so the chosen game date and time are still there next time.
    var date      : Date            = GameDayDateStore.load() ?? Date() {
        didSet { GameDayDateStore.save(date) }
    }
    var address   : String          = ""

    /// One photo per kind of post (halftime, final, game day).
    private var photoStates: [TemplateKind: PhotoState] = [:]

    /// Halftime and final have separate scores. They are saved on every change,
    /// so they survive an app restart.
    private var scores: [String: ScorePair] = ScoreStore.load()

    /// Overlay choice and orientation per kind of post, saved across launches.
    private var looks: [String: KindLook] = LookStore.load() {
        didSet { noteStyleChange(before: StyleSnapshot(looks: oldValue, textOffsets: textOffsets, gameDaySetups: gameDaySetups)) }
    }

    /// Where the user dragged the title of halftime/final (per post kind and format).
    private var textOffsets: [String: SlotOffset] = TextLayoutStore.load() {
        didSet { noteStyleChange(before: StyleSnapshot(looks: looks, textOffsets: oldValue, gameDaySetups: gameDaySetups)) }
    }

    /// Game day layout, logo arrangement and address per home team.
    private var gameDaySetups: [String: GameDaySetup] = GameDaySetupStore.load() {
        didSet { noteStyleChange(before: StyleSnapshot(looks: looks, textOffsets: textOffsets, gameDaySetups: oldValue)) }
    }

    // MARK: - Undo history of the look (colors, sizes, positions, overlay), not of scores, texts or photos

    /// Everything that makes up the look of the posts.
    struct StyleSnapshot: Equatable {
        var looks         : [String: KindLook]
        var textOffsets   : [String: SlotOffset]
        var gameDaySetups : [String: GameDaySetup]
    }

    private(set) var undoStack: [StyleSnapshot] = []
    private(set) var redoStack: [StyleSnapshot] = []
    var canUndo: Bool { !undoStack.isEmpty }
    var canRedo: Bool { !redoStack.isEmpty }

    /// Hold-to-compare: shows the photo without overlay and texts while true.
    var showOriginal: Bool = false

    /// The state before a series of quick changes (a slider drag is many changes, but one step to undo).
    @ObservationIgnored private var burstStart: StyleSnapshot?
    @ObservationIgnored private var historyTask: Task<Void, Never>?
    @ObservationIgnored private var applyingHistory: Bool = false

    /// Looks the user saved by name (per league).
    var savedLooks: [SavedLook] = SavedLookStore.load()

    /// Player of the match: names, number and statistics (saved per league).
    var player: PlayerInfo = PlayerStore.load() {
        didSet { PlayerStore.save(player) }
    }

    /// true: dragging in the preview moves the texts; false: it pans the photo.
    var movingTexts = false { didSet { if !movingTexts { selectedTarget = nil; multiSelectMode = false } } }

    /// Layout tool: the item that is selected and moves when the user drags (anywhere) or uses the arrows.
    var selectedTarget: MoveTarget? {
        // Anything that sets the selection directly (chips, tap, the x button) drops the extra selection;
        // `toggleSelection` keeps it.
        didSet { if !keepMultiSelection { multiSelection = [] } }
    }

    /// More items selected together with `selectedTarget` (align, distribute, group, move together).
    var multiSelection: Set<MoveTarget> = []
    /// true: tapping an item in the preview or a chip adds it to or removes it from the selection.
    var multiSelectMode = false
    @ObservationIgnored var keepMultiSelection = false
    /// While several items move together, the others are not used as snap targets for the dragged one.
    @ObservationIgnored var snapIgnore: Set<MoveTarget> = []

    /// Groups of items that are selected and moved together, per kind of post.
    var groupsByKind: [String: [[MoveTarget]]] = ItemGroupStore.load() {
        didSet { ItemGroupStore.save(groupsByKind) }
    }

    /// Guide lines shown while a dragged item sits exactly in the middle of the canvas.
    struct SnapGuide: Equatable {
        var vertical   = false     // item is centered horizontally
        var horizontal = false     // item is centered vertically
        /// Vertical lines (x as 0...1) where the item lines up with another item.
        var linesX     : [Double] = []
        /// Horizontal lines (y as 0...1) where the item lines up with another item.
        var linesY     : [Double] = []
        /// Edges of the safe zone the dragged item is snapped to (x or y as 0...1).
        var safeX      : [Double] = []
        var safeY      : [Double] = []
    }
    var snapGuide = SnapGuide()

    /// The safe zone is shown: items snap to its edges (set by the editor view).
    var safeZoneOn: Bool = false

    /// Snap to a grid while moving things (one setting for the whole app). `gridStep` is the cell width as a
    /// fraction of the canvas width; the cells are square.
    var gridOn: Bool = UserDefaults.standard.bool(forKey: "ScorePost.grid.on") {
        didSet { UserDefaults.standard.set(gridOn, forKey: "ScorePost.grid.on") }
    }
    var gridStep: Double = {
        let stored: Double = UserDefaults.standard.double(forKey: "ScorePost.grid.step")
        return stored > 0 ? stored : 0.05
    }() {
        didSet { UserDefaults.standard.set(gridStep, forKey: "ScorePost.grid.step") }
    }

    /// The league the editor works in. Scores, looks, positions, photos and the chosen teams belong to it.
    private(set) var leagueID: UUID? = LeagueScope.current

    init() {
        loadSessionPhotos()
        applyMaskFormat()
        clampTransform()
    }

    /// Halftime and final photos survive the app being ended in the background.
    private func loadSessionPhotos() {
        for kind in [TemplateKind.halftime, .final, .player] {
            if let stored = SessionPhotoStore.shared.load(kind: kind) {
                photoStates[kind] = PhotoState(image: stored.image, transform: stored.transform)
            }
        }
    }

    /// Switches to another league. Everything that is stored per league is reloaded: scores, looks, positions,
    /// Game Day setups, the halftime/final photos and the last home and away team.
    /// Pass the teams (at least those of the new league); the stored teams are looked up among them.
    func switchLeague(to id: UUID, teams: [Team], force: Bool = false) {
        guard force || id != leagueID else { return }
        LeagueScope.setCurrent(id)
        leagueID      = id

        applyingHistory = true
        scores        = ScoreStore.load()
        looks         = LookStore.load()
        textOffsets   = TextLayoutStore.load()
        gameDaySetups = GameDaySetupStore.load()
        savedLooks    = SavedLookStore.load()
        groupsByKind  = ItemGroupStore.load()
        applyingHistory = false
        burstStart    = nil
        undoStack     = []
        redoStack     = []
        player        = PlayerStore.load()
        date          = GameDayDateStore.load() ?? Date()

        photoStates   = [:]
        loadSessionPhotos()

        homeTeam      = nil
        awayTeam      = nil
        address       = ""
        movingTexts   = false
        snapGuide     = SnapGuide()

        restoreTeams(teams)       // loads the Game Day photo and address of the stored home team
        applyMaskFormat()
        clampTransform()
    }

    // MARK: - Scores

    var homeScore: Int {
        get { scores[template.kind.rawValue]?.home ?? 0 }
        set {
            scores[template.kind.rawValue, default: ScorePair()].home = min(max(newValue, 0), 199)
            ScoreStore.save(scores)
        }
    }

    var awayScore: Int {
        get { scores[template.kind.rawValue]?.away ?? 0 }
        set {
            scores[template.kind.rawValue, default: ScorePair()].away = min(max(newValue, 0), 199)
            ScoreStore.save(scores)
        }
    }

    // MARK: - Title

    /// Title text of the current kind of post. It is saved per kind and league; until it is edited
    /// it is the default of the template.
    var title: String {
        get { looks[template.kind.rawValue]?.title ?? template.defaultTitle }
        set {
            looks[template.kind.rawValue, default: newLook].title = newValue == template.defaultTitle ? nil : newValue
            LookStore.save(looks)
        }
    }

    var hasCustomTitle: Bool { looks[template.kind.rawValue]?.title != nil }

    func resetTitle() { title = template.defaultTitle }

    // MARK: - Overlay and layout

    var maskChoice: MaskChoice {
        get { looks[template.kind.rawValue]?.mask ?? .builtIn }
        set {
            looks[template.kind.rawValue, default: newLook].mask = newValue
            LookStore.save(looks)
        }
    }

    /// How dark the built-in overlay makes the photo. Game Day starts light so the photo stays brilliant.
    var overlayDim: Double {
        get { looks[template.kind.rawValue]?.dim ?? (template.kind == .gameDay ? 0.4 : 1.0) }
        set {
            looks[template.kind.rawValue, default: newLook].dim = min(max(newValue, 0), 1)
            LookStore.save(looks)
        }
    }

    var customMask: MaskRef? {
        if case .custom(let mask) = maskChoice { return mask }
        return nil
    }

    /// Horizontal or vertical (left/right) arrangement of logos and scores.
    /// With an imported overlay the orientation comes from the overlay itself.
    var orientation: LayoutOrientation {
        get { customMask?.orientation ?? looks[template.kind.rawValue]?.orientation ?? (template.kind == .player ? .verticalLeft : .horizontal) }
        set {
            looks[template.kind.rawValue, default: newLook].orientation = newValue
            LookStore.save(looks)
        }
    }

    /// An imported overlay is drawn for exactly one format; it would be distorted in any other.
    var availableFormats: [CanvasFormat] {
        customMask.map { [$0.format] } ?? template.formats
    }

    /// The template variant to draw: format from the template, overlay and slot layout
    /// from the current overlay choice and orientation.
    var variant: TemplateVariant? {
        guard var result = baseVariant else { return nil }
        let isGameDay = template.kind == .gameDay

        // Offsets are sanitized and clamped here, so a stored value that no longer fits the layout
        // (or is not a number) can never push an item out of the canvas.
        let base = result.slots
        for i in result.slots.indices {
            guard let target = result.slots[i].kind.moveTarget(isGameDay: isGameDay, freeLogos: freeLogos),
                  let r = unionRect(of: target, in: base) else { continue }
            let o = clamped(offset(for: target), rect: r, target: target)
            result.slots[i].rect.x += o.dx
            result.slots[i].rect.y += o.dy
        }

        // Own size of each team logo: the frame grows or shrinks around its center
        for i in result.slots.indices where result.slots[i].kind.isLogo {
            let factor: Double = min(max(logoScale(home: result.slots[i].kind == .homeLogo), 0.4), 1.6)
            if factor == 1.0 { continue }
            var r: NormalizedRect = result.slots[i].rect
            let cx: Double = r.x + r.width / 2
            let cy: Double = r.y + r.height / 2
            r.width  *= factor
            r.height *= factor
            r.x = cx - r.width / 2
            r.y = cy - r.height / 2
            result.slots[i].rect = r
        }

        // Free rotation and glow of the logos and sponsors
        for i in result.slots.indices where result.slots[i].kind.isLogo || result.slots[i].kind == .sponsor || result.slots[i].kind == .sponsor2 {
            let own: PartStyle = ownLook(for: result.slots[i].kind)
            result.slots[i].style.angle       = own.angle
            result.slots[i].style.glowHex     = own.glowHex
            result.slots[i].style.glowSize    = own.glowSize
            result.slots[i].style.glowSpread  = own.glowSpread
            result.slots[i].style.glowOpacity = own.glowOpacity
            result.slots[i].style.logoBorderHex   = own.border == true ? (own.strokeHex ?? "#FFFFFF") : nil
            result.slots[i].style.logoBorderWidth = own.borderWidth
        }

        // Text color and size of this kind of post
        let ts = textSettings

        for i in result.slots.indices where !result.slots[i].kind.isLogo && result.slots[i].kind != .sponsor && result.slots[i].kind != .sponsor2 {
            let kind = result.slots[i].kind
            var style = result.slots[i].style
            style.fillHex = ts.fillHex
            let own: PartStyle = ownLook(for: kind)
            if let ownFill = own.fillHex { style.fillHex = ownFill }
            if kind != .separator {
                if !ts.outline { style.strokeHex = nil } else if style.strokeHex != nil { style.strokeHex = ts.strokeHex }
                // The title scales through its frame (below), so the frame always shows its real size
                if kind != .title {
                    var factor: Double = 1.0
                    if kind.isStatValue {
                        factor = part("value").scale ?? ts.scoreScale
                    } else if kind.isStatLabel {
                        factor = part("label").scale ?? ts.labelScale ?? 1.0
                    } else if kind == .firstName || kind == .lastName {
                        let shared: Double = (ts.nameScale ?? 1.0) * (kind == .firstName ? SampleTemplates.firstNameRatio : 1.0)
                        factor = part(kind == .firstName ? "first" : "last").scale ?? shared
                        if factor > 1 {
                            // A text shrinks to fit the height of its frame: above 100 % the frame grows, so the
                            // percentage keeps working (the same for both names).
                            var grown: NormalizedRect = result.slots[i].rect
                            let centerY: Double = grown.y + grown.height / 2
                            grown.height *= factor
                            grown.y = centerY - grown.height / 2
                            result.slots[i].rect = grown
                            factor = 1.0
                        }
                    } else if kind == .number {
                        factor = part("number").scale ?? 1.0
                        if factor > 1 {
                            // Bigger than its area (up to 300 %): the frame grows around its center, so the number
                            // can cover the photo. The text size follows the frame height.
                            var grown: NormalizedRect = result.slots[i].rect
                            let centerX: Double = grown.x + grown.width / 2
                            let centerY: Double = grown.y + grown.height / 2
                            grown.width  *= factor
                            grown.height *= factor
                            grown.x = centerX - grown.width / 2
                            grown.y = centerY - grown.height / 2
                            result.slots[i].rect = grown
                            factor = 1.0
                        }
                    } else {
                    switch kind {
                        case .homeScore, .awayScore: factor = ts.scoreScale
                        case .dateTime, .time      : factor = ts.dateScale ?? 1.0
                        case .versus               : factor = ts.vsScale ?? 1.0
                        case .address              : factor = ts.addressScale ?? 1.0
                        case .homeName, .awayName, .text1, .text2, .text3, .text4, .text5: factor = 1.0
                        default                    : factor = ts.textScale
                    }
                    }
                    style.fontScale *= factor
                }
            }
            if kind == .title {
                // Independent of logos and scores: the frame grows from the edge next to the scores
                // (Game Day: from its center) and may be wider than the page margins, up to the canvas width.
                var r        = result.slots[i].rect
                let cx       = r.x + r.width / 2
                let newH     = r.height * ts.textScale
                let newW     = ts.textScale > 1 ? min(r.width * ts.textScale, 2 * min(cx, 1 - cx)) : r.width
                if isGameDay {
                    r.y += (r.height - newH) / 2
                } else if orientation != .horizontalTop {
                    r.y += r.height - newH                      // grows upwards, away from the scores
                }
                r.height = newH
                r.x      = cx - newW / 2
                r.width  = newW
                result.slots[i].rect = r
            }
            if kind.isScore {
                let ownBox : String? = own.boxHex
                style.fillHex = own.fillHex ?? ts.scoreFillHex ?? ts.fillHex
                let outlined: Bool? = own.outlined
                style.glowHex     = own.glowHex
                style.glowSize    = own.glowSize
                style.glowSpread  = own.glowSpread
                style.glowOpacity = own.glowOpacity
                style.gradientAmount = own.gradient
                if outlined == true, ts.scoreBox != true { style.hollow = true }
                if ts.scoreBox == true {
                    // Colored box behind the digits: no outline, smaller digits so the box has room around them
                    style.boxHex     = ownBox ?? ts.scoreBoxHex ?? "#FFE600"
                    style.strokeHex  = nil
                    style.fontScale *= ScoreBoxMetrics.fontFactor
                }
            }
            style.angle = own.angle
            if !kind.isScore, kind != .separator {
                style.glowHex     = own.glowHex
                style.glowSize    = own.glowSize
                style.glowSpread  = own.glowSpread
                style.glowOpacity = own.glowOpacity
                style.gradientAmount = own.gradient
                if own.outlined ?? (ts.textOutlined == true) { style.hollow = true }
                // Own border: on (own or shared color), off, or only another color for the border that is there anyway
                if own.border == true {
                    style.strokeHex = own.strokeHex ?? ts.strokeHex
                } else if own.border == false {
                    style.strokeHex = nil
                } else if let ownStroke = own.strokeHex, style.strokeHex != nil {
                    style.strokeHex = ownStroke
                }
            }
            // Width of the border (or of the line of outlined text): own multiple, else the shared one
            if kind != .separator, style.strokeHex != nil || style.hollow == true {
                style.strokeWidth *= own.borderWidth ?? ts.borderWidth ?? 1.0
            }
            if kind == .address {
                // A long address that would shrink a lot goes on two centered rows; the frame grows upwards
                let canvas: CGSize = format.size
                let rect: NormalizedRect = result.slots[i].rect
                let wide: CGFloat = CGFloat(rect.width) * canvas.width
                let size: CGFloat = CGFloat(rect.height) * canvas.height * CGFloat(style.fontScale)
                if AddressWrap.needsTwoLines(text: address, fontName: fontName(for: kind), fontSize: size, width: wide) {
                    style.twoLines = true
                    result.slots[i].rect.y      -= rect.height
                    result.slots[i].rect.height *= 2
                }
            }
            if isGameDay, let key = kind.styleKey {
                let item: ItemStyle = itemStyle(key)
                if let hex = item.fillHex { style.fillHex = hex }
                style.fontScale *= item.scale ?? 1.0
                style.item = item == ItemStyle() ? nil : item
            }
            if template.kind == .player, kind == .title {
                let item: ItemStyle = itemStyle(ItemKey.playerTitle)
                style.item = item == ItemStyle() ? nil : item
            }
            // Alignment, width of the frame and text box (wrapped lines). The frame stays centered on the same point.
            style.align = own.align
            let ownTurns: Int = ((own.turns ?? 0) % 4 + 4) % 4
            if ownTurns == 0, kind != .separator, kind != .address, !kind.isScore, own.boxWidth != nil || own.wrap == true {
                let canvas: CGSize = format.size
                var r: NormalizedRect = result.slots[i].rect
                let cx: Double = r.x + r.width / 2
                let cy: Double = r.y + r.height / 2
                let factor: Double = min(max(own.boxWidth ?? 1.0, 0.2), 3.0)
                let newW: Double = max(min(r.width * factor, 2 * min(cx, 1 - cx)), 0.05)
                if own.wrap == true, style.item?.canWrap ?? true {
                    let heightPx: CGFloat = CGFloat(r.height) * canvas.height
                    let fontPx: CGFloat = heightPx * CGFloat(style.fontScale)
                    let raw: String = displayText(for: kind)
                    let shown: String = style.item?.uppercase == true ? raw.uppercased() : raw
                    let font: UIFont = ScoreFontFitter.uiFont(fontName(for: kind), size: fontPx)
                    let lines: Int = max(GlyphLayout.wrap(text: shown, font: font, tracking: CGFloat(style.item?.tracking ?? 0) * fontPx,
                                                          width: CGFloat(newW) * canvas.width).count, 1)
                    let newHeightPx: CGFloat = max(CGFloat(lines) * GlyphLayout.lineHeight(font), 1)
                    let newH: Double = Double(newHeightPx / canvas.height)
                    r.y = cy - newH / 2
                    r.height = newH
                    style.fontScale = Double(fontPx / newHeightPx)
                    style.wrap = true
                }
                r.x = cx - newW / 2
                r.width = newW
                result.slots[i].rect = r
            }
            // Rotated text (title, subtitle): the frame turns around its center. For a quarter turn it becomes
            // as long as the text, so the selection frame and the touch area fit the text.
            let turns: Int = ((own.turns ?? 0) % 4 + 4) % 4
            if turns != 0, kind == .title || kind == .text2 {
                style.turns = turns
                if turns % 2 == 1 {
                    let canvas: CGSize = format.size
                    let old: NormalizedRect = result.slots[i].rect
                    let heightPx: CGFloat = CGFloat(old.height) * canvas.height
                    let fontPx: CGFloat = heightPx * CGFloat(style.fontScale)
                    let shown: String = kind == .title ? title : extraText(for: kind)
                    let text: String = style.item?.uppercase == true ? shown.uppercased() : shown
                    let tracking: CGFloat = CGFloat(style.item?.tracking ?? 0) * fontPx * CGFloat(text.count)
                    let natural: CGFloat = ScoreFontFitter.textWidth(text: text, fontName: fontName(for: kind), size: fontPx)
                                         + tracking + fontPx * 0.3
                    let lengthPx: CGFloat = min(max(natural, heightPx), canvas.height * 2.0)
                    let cx: Double = old.x + old.width / 2
                    let cy: Double = old.y + old.height / 2
                    let newW: Double = Double(heightPx / canvas.width)
                    let newH: Double = Double(lengthPx / canvas.height)
                    result.slots[i].rect = NormalizedRect(x: cx - newW / 2, y: cy - newH / 2, width: newW, height: newH)
                }
            }
            result.slots[i].style = style
        }
        return result
    }

    /// A fresh look for the current kind of post. Its orientation must be the same as the default used when nothing
    /// is stored yet (the player post starts vertical), otherwise the first change of any setting flips the layout.
    private var newLook: KindLook {
        var look: KindLook = KindLook()
        look.orientation = template.kind == .player ? .verticalLeft : .horizontal
        return look
    }

    /// Color and size of the texts, saved per kind of post.
    var textSettings: TextStyleSettings {
        get { looks[template.kind.rawValue]?.text ?? TextStyleSettings() }
        set {
            looks[template.kind.rawValue, default: newLook].text = newValue
            LookStore.save(looks)
        }
    }

    /// Font of title, date/time and address (PostScript name; empty = built-in system style). Saved per kind of post.
    var fontName: String {
        get { textSettings.fontName ?? "" }
        set { textSettings.fontName = newValue }
    }

    /// The user's choice for the score font: nil = same as the text font.
    var scoreFontChoice: String? {
        get { textSettings.scoreFontName }
        set { textSettings.scoreFontName = newValue }
    }

    /// Own settings of one part of the player post (empty = shared settings).
    func part(_ key: String) -> PartStyle {
        textSettings.parts?[key] ?? PartStyle()
    }

    func setPart(_ key: String, _ value: PartStyle) {
        var settings: TextStyleSettings = textSettings
        var dict: [String: PartStyle] = settings.parts ?? [:]
        dict[key] = value == PartStyle() ? nil : value
        settings.parts = dict.isEmpty ? nil : dict
        textSettings = settings
    }

    /// The text a slot shows (the same as the preview draws).
    func displayText(for kind: SlotKind) -> String {
        switch kind {
            case .title                           : return title
            case .dateTime                        : return dateString
            case .time                            : return timeString
            case .homeName                        : return homeTeam?.name ?? ""
            case .awayName                        : return awayTeam?.name ?? ""
            case .text1, .text2, .text3, .text4, .text5 : return extraText(for: kind)
            case .address                         : return address
            case .versus                          : return versusText
            default                               : return player.text(for: kind)
        }
    }

    /// The key of the text part a slot belongs to in `ownLook`/`setOwnLook`: a Game Day item key, or a part key.
    private func lookKey(for kind: SlotKind) -> String? {
        template.kind == .gameDay ? kind.styleKey : kind.partKey
    }

    /// Own look (font, color, border, outline) of the part a slot belongs to. Game Day keeps it in the item styles of the
    /// home team, the other kinds of post in the text settings. Every field nil = the shared setting.
    func ownLook(for kind: SlotKind) -> PartStyle {
        guard let key = lookKey(for: kind) else { return PartStyle() }
        return partLook(key)
    }

    /// Own look of one part by key (a Game Day item key or a part key).
    func partLook(_ key: String) -> PartStyle {
        guard template.kind == .gameDay else { return part(key) }
        let item: ItemStyle = itemStyle(key)
        return PartStyle(fontName: item.fontName, scale: item.scale, outlined: item.outlined, fillHex: item.fillHex,
                         border: item.border, strokeHex: item.strokeHex, borderWidth: item.borderWidth, turns: item.turns,
                         angle: item.angle, glowHex: item.glowHex, glowSize: item.glowSize, glowSpread: item.glowSpread,
                         glowOpacity: item.glowOpacity, gradient: item.gradient,
                         align: item.align, wrap: item.wrap, boxWidth: item.boxWidth)
    }

    func setPartLook(_ look: PartStyle, key: String) {
        guard template.kind == .gameDay else { setPart(key, look); return }
        var item: ItemStyle = itemStyle(key)
        item.scale     = look.scale
        item.fontName  = look.fontName
        item.outlined  = look.outlined
        item.fillHex   = look.fillHex
        item.border    = look.border
        item.strokeHex = look.strokeHex
        item.borderWidth = look.borderWidth
        item.turns     = look.turns
        item.angle       = look.angle
        item.glowHex     = look.glowHex
        item.glowSize    = look.glowSize
        item.glowSpread  = look.glowSpread
        item.glowOpacity = look.glowOpacity
        item.gradient    = look.gradient
        item.align       = look.align
        item.wrap        = look.wrap
        item.boxWidth    = look.boxWidth
        setItemStyle(item, key: key)
    }

    /// Font a slot is drawn with: the own font of its part (player post), else the text or score font.
    func fontName(for kind: SlotKind) -> String {
        if let own = ownLook(for: kind).fontName { return own }
        return kind.usesScoreFont ? scoreFontName : fontName
    }

    /// Font the scores are drawn with.
    var scoreFontName: String { textSettings.scoreFontName ?? fontName }

    /// The variant before the user's offsets are applied.
    private var baseVariant: TemplateVariant? {
        guard var result = template.variant(for: format) else { return nil }

        switch maskChoice {
            case .builtIn          : break
            case .noOverlay        : result.mask = .none
            case .custom(let mask) : result.mask = .file(mask.fileName)
        }
        result.orientation = orientation
        result.dim         = overlayDim
        result.overlayHex  = overlayHex

        let options = LayoutOptions(separator: showSeparator, logos: showLogos ? logoSize : nil, showTitle: showTitle,
                                    showDateTime: showDateTime,
                                    showTime: showTime,
                                    showAddress: showAddress && !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                                    logosAbove: logosAboveActive,
                                    showVersus: !freeLogos || freeVersus,
                                    names: template.kind == .gameDay && !logosVertical ? namesMode : .off,
                                    extras: (0..<5).map { (index: Int) -> Bool in template.kind == .gameDay && extraActive(index) })
        if template.kind == .gameDay {
            result.slots = SampleTemplates.gameDaySlots(format, vertical: logosVertical, options: options)
        } else if template.kind == .player {
            result.slots = SampleTemplates.playerSlots(format, orientation: orientation, box: customMask?.box,
                                                       statCount: player.statCount, showTitle: showTitle)
        } else {
            result.slots = SampleTemplates.scoreSlots(format, orientation: orientation, box: customMask?.box, options: options)
        }

        // The sponsor logo comes last, so it is drawn on top of everything else
        if let sponsor = activeSponsor {
            result.slots.append(SampleTemplates.sponsorSlot(format, orientation: orientation,
                                                            isGameDay: template.kind == .gameDay,
                                                            aspect: sponsor.aspect, scale: sponsorScale))
        }
        if template.kind != .gameDay, let sponsor = activeSponsor2 {
            result.slots.append(SampleTemplates.sponsorSlot(format, orientation: orientation, isGameDay: false,
                                                            aspect: sponsor.aspect, scale: sponsor2Scale, second: true))
        }
        return result
    }

    // MARK: - Sponsor

    /// The sponsors of the library (set from the SwiftData query).
    private(set) var sponsors: [UUID: SponsorRef] = [:]

    func refreshSponsors(_ items: [Sponsor]) {
        sponsors = Dictionary(items.map { ($0.id, SponsorRef($0)) }, uniquingKeysWith: { first, _ in first })
    }

    /// Sponsor of the current kind of post, saved per kind and league. nil = no sponsor.
    var sponsorID: UUID? {
        get { looks[template.kind.rawValue]?.sponsorID }
        set {
            looks[template.kind.rawValue, default: newLook].sponsorID = newValue
            LookStore.save(looks)
        }
    }

    /// Width of the sponsor logo as a fraction of the canvas width.
    var sponsorScale: Double {
        get { looks[template.kind.rawValue]?.sponsorScale ?? 0.22 }
        set {
            looks[template.kind.rawValue, default: newLook].sponsorScale = min(max(newValue, 0.08), 0.5)
            LookStore.save(looks)
        }
    }

    /// The chosen sponsor, if it still exists in the library.
    var activeSponsor: SponsorRef? { sponsorID.flatMap { sponsors[$0] } }

    /// Second sponsor of halftime/final posts. nil = none.
    var sponsor2ID: UUID? {
        get { looks[template.kind.rawValue]?.sponsor2ID }
        set {
            looks[template.kind.rawValue, default: newLook].sponsor2ID = newValue
            LookStore.save(looks)
        }
    }

    var sponsor2Scale: Double {
        get { looks[template.kind.rawValue]?.sponsor2Scale ?? 0.22 }
        set {
            looks[template.kind.rawValue, default: newLook].sponsor2Scale = min(max(newValue, 0.08), 0.5)
            LookStore.save(looks)
        }
    }

    var activeSponsor2: SponsorRef? { sponsor2ID.flatMap { sponsors[$0] } }

    /// Team logos can be switched off (e.g. when the overlay already contains them).
    var showLogos: Bool {
        get { looks[template.kind.rawValue]?.showLogos ?? true }
        set {
            looks[template.kind.rawValue, default: newLook].showLogos = newValue
            LookStore.save(looks)
        }
    }

    /// Halftime/final in a horizontal arrangement: the logos stand above their scores (the user's choice).
    var logosAbove: Bool {
        get { looks[template.kind.rawValue]?.logosAbove ?? false }
        set {
            looks[template.kind.rawValue, default: newLook].logosAbove = newValue
            LookStore.save(looks)
        }
    }

    /// Whether the "logos above" layout is really used: it needs logos, a horizontal arrangement and a score post.
    var logosAboveActive: Bool {
        template.kind != .gameDay && orientation.isHorizontal && showLogos && logosAbove
    }

    /// Own size of the home or away logo (1 = the size of the logo size setting).
    func logoScale(home: Bool) -> Double {
        let look: KindLook? = looks[template.kind.rawValue]
        return (home ? look?.homeLogoScale : look?.awayLogoScale) ?? 1.0
    }

    func setLogoScale(_ value: Double, home: Bool) {
        var look: KindLook = looks[template.kind.rawValue] ?? newLook
        let stored: Double? = abs(value - 1.0) < 0.005 ? nil : value
        if home { look.homeLogoScale = stored } else { look.awayLogoScale = stored }
        looks[template.kind.rawValue] = look
        LookStore.save(looks)
    }

    /// Small, medium or large team logos.
    var logoSize: LogoSize {
        get { looks[template.kind.rawValue]?.logoSize ?? .medium }
        set {
            looks[template.kind.rawValue, default: newLook].logoSize = newValue
            LookStore.save(looks)
        }
    }

    /// Title text ("FINAL", "GAME DAY" ...), can be switched off when the overlay already contains it.
    var showTitle: Bool {
        get {
            // Default as before: shown on the built-in horizontal layout and on game day, hidden with an
            // imported overlay or the vertical layout (the user can switch it on there).
            looks[template.kind.rawValue]?.showTitle
                ?? (template.kind == .gameDay || template.kind == .player || (customMask == nil && orientation.isHorizontal))
        }
        set {
            looks[template.kind.rawValue, default: newLook].showTitle = newValue
            LookStore.save(looks)
        }
    }


    /// Game day: the time row, independent of the date.
    var showTime: Bool {
        get { looks[template.kind.rawValue]?.showTime ?? true }
        set {
            looks[template.kind.rawValue, default: newLook].showTime = newValue
            LookStore.save(looks)
        }
    }

    /// Game day: the date row.
    var showDateTime: Bool {
        get { looks[template.kind.rawValue]?.showDateTime ?? true }
        set {
            looks[template.kind.rawValue, default: newLook].showDateTime = newValue
            LookStore.save(looks)
        }
    }

    /// Game day: address line.
    var showAddress: Bool {
        get { looks[template.kind.rawValue]?.showAddress ?? true }
        set {
            looks[template.kind.rawValue, default: newLook].showAddress = newValue
            LookStore.save(looks)
        }
    }

    /// Thin line between the two scores (default: on for final, off for halftime).
    var showSeparator: Bool {
        get { looks[template.kind.rawValue]?.separator ?? (template.kind == .final) }
        set {
            looks[template.kind.rawValue, default: newLook].separator = newValue
            LookStore.save(looks)
        }
    }

    // MARK: - Game day setup (per home team)

    private var setupKey: String { homeTeam?.id.uuidString ?? "none" }

    /// Game day: logos side by side or stacked, with the "vs" in between.
    var logosVertical: Bool {
        get { gameDaySetups[setupKey]?.logosVertical ?? false }
        set {
            gameDaySetups[setupKey, default: GameDaySetup()].logosVertical = newValue
            GameDaySetupStore.save(gameDaySetups)
        }
    }

    /// Game day: each logo (and the "vs") is placed on its own instead of moving as a group.
    var logosFree: Bool {
        get { gameDaySetups[setupKey]?.logosFree ?? false }
        set {
            let wasFree: Bool = logosFree
            gameDaySetups[setupKey, default: GameDaySetup()].logosFree = newValue
            if newValue && !wasFree { seedFreeLogoOffsets() }
            GameDaySetupStore.save(gameDaySetups)
        }
    }

    /// Free logos: show the "vs" between them (off by default).
    var freeVersus: Bool {
        get { gameDaySetups[setupKey]?.freeVersus ?? false }
        set {
            gameDaySetups[setupKey, default: GameDaySetup()].freeVersus = newValue
            GameDaySetupStore.save(gameDaySetups)
        }
    }

    /// True for a game day post with free logos.
    private var freeLogos: Bool { template.kind == .gameDay && logosFree }

    /// Switching to free logos keeps the positions the group had: the group's offset becomes the offset of
    /// both logos and of the "vs" (only where they have none yet).
    private func seedFreeLogoOffsets() {
        guard let setup = gameDaySetups[setupKey] else { return }
        let vertical: Bool     = setup.logosVertical
        let groupName: String  = vertical ? "logoGroupV" : "logoGroup"
        let suffix: String     = vertical ? "|V" : "|H"
        var added: [String: SlotOffset] = [:]
        for (key, value) in setup.offsets {
            let parts: [String] = key.components(separatedBy: "|")
            guard parts.count == 2, parts[1] == groupName else { continue }
            for name in ["homeLogo", "awayLogo", "divider"] {
                let newKey: String = "\(parts[0])|\(name)\(suffix)"
                if setup.offsets[newKey] == nil { added[newKey] = value }
            }
        }
        for (key, value) in added { gameDaySetups[setupKey, default: GameDaySetup()].offsets[key] = value }
    }

    // MARK: - Game day design (per home team)

    private func saveSetups() { GameDaySetupStore.save(gameDaySetups) }

    var namesMode: NameMode {
        get { NameMode(rawValue: gameDaySetups[setupKey]?.namesMode ?? "") ?? .off }
        set { gameDaySetups[setupKey, default: GameDaySetup()].namesMode = newValue.rawValue; saveSetups() }
    }

    var versusMode: VersusMode {
        get { VersusMode(rawValue: gameDaySetups[setupKey]?.versusMode ?? "") ?? .vs }
        set { gameDaySetups[setupKey, default: GameDaySetup()].versusMode = newValue.rawValue; saveSetups() }
    }

    var versusCustom: String {
        get { gameDaySetups[setupKey]?.versusCustom ?? "" }
        set { gameDaySetups[setupKey, default: GameDaySetup()].versusCustom = newValue; saveSetups() }
    }

    /// The text between the teams: "vs" (always on halftime/final), "at", "@" or the user's own.
    var versusText: String {
        guard template.kind == .gameDay else { return "vs" }
        switch versusMode {
            case .vs     : return "vs"
            case .at     : return "at"
            case .symbol : return "@"
            case .custom :
                let custom: String = versusCustom.trimmingCharacters(in: .whitespacesAndNewlines)
                return custom.isEmpty ? "vs" : custom
        }
    }

    /// Replaces the formatted date ("TONIGHT") when not empty.
    var dateText: String {
        get { gameDaySetups[setupKey]?.dateText ?? "" }
        set { gameDaySetups[setupKey, default: GameDaySetup()].dateText = newValue; saveSetups() }
    }

    var timeText: String {
        get { gameDaySetups[setupKey]?.timeText ?? "" }
        set { gameDaySetups[setupKey, default: GameDaySetup()].timeText = newValue; saveSetups() }
    }

    /// Date and time as shown on the post (format and language: Game Day tab).
    var dateString: String {
        let custom: String = dateText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let settings: TextStyleSettings = textSettings
        return PostDateFormat.dateString(date,
                                         style: PostDateStyle(rawValue: settings.dateStyle ?? "") ?? .numeric,
                                         pattern: settings.datePattern,
                                         language: PostDateLanguage(rawValue: settings.dateLanguage ?? "") ?? .en)
    }

    var timeString: String {
        let custom: String = timeText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !custom.isEmpty { return custom }
        let settings: TextStyleSettings = textSettings
        return PostDateFormat.timeString(date,
                                         style: PostTimeStyle(rawValue: settings.timeStyle ?? "") ?? .h24,
                                         pattern: settings.timePattern,
                                         language: PostDateLanguage(rawValue: settings.dateLanguage ?? "") ?? .en)
    }

    /// The five free text lines (index 0...4) and whether each is switched on.
    var extraTexts: [String] {
        get {
            var list: [String] = gameDaySetups[setupKey]?.extraTexts ?? []
            while list.count < 5 { list.append("") }
            return Array(list.prefix(5))
        }
        set { gameDaySetups[setupKey, default: GameDaySetup()].extraTexts = newValue; saveSetups() }
    }

    var extraOn: [Bool] {
        get {
            var list: [Bool] = gameDaySetups[setupKey]?.extraOn ?? []
            while list.count < 5 { list.append(true) }
            return Array(list.prefix(5))
        }
        set { gameDaySetups[setupKey, default: GameDaySetup()].extraOn = newValue; saveSetups() }
    }

    /// Shown only when switched on and not empty.
    func extraActive(_ index: Int) -> Bool {
        guard index >= 0, index < 5 else { return false }
        return extraOn[index] && !extraTexts[index].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Text of a free line slot (.text1 ... .text5).
    func extraText(for kind: SlotKind) -> String {
        switch kind {
            case .text1 : return extraTexts[0]
            case .text2 : return extraTexts[1]
            case .text3 : return extraTexts[2]
            case .text4 : return extraTexts[3]
            case .text5 : return extraTexts[4]
            default     : return ""
        }
    }

    func itemStyle(_ key: String) -> ItemStyle {
        if key == ItemKey.playerTitle { return textSettings.titleItem ?? ItemStyle() }
        return gameDaySetups[setupKey]?.styles?[key] ?? ItemStyle()
    }

    func setItemStyle(_ style: ItemStyle, key: String) {
        if key == ItemKey.playerTitle {
            textSettings.titleItem = style == ItemStyle() ? nil : style
            return
        }
        var styles: [String: ItemStyle] = gameDaySetups[setupKey]?.styles ?? [:]
        if style == ItemStyle() { styles[key] = nil } else { styles[key] = style }
        gameDaySetups[setupKey, default: GameDaySetup()].styles = styles.isEmpty ? nil : styles
        saveSetups()
    }

    /// Back to the plain Game Day design (positions, address and logo arrangement stay).
    func resetDesign() {
        var setup: GameDaySetup = gameDaySetups[setupKey] ?? GameDaySetup()
        setup.styles = nil
        setup.extraTexts = nil
        setup.extraOn = nil
        setup.namesMode = nil
        setup.versusMode = nil
        setup.versusCustom = nil
        setup.dateText = nil
        setup.timeText = nil
        gameDaySetups[setupKey] = setup
        saveSetups()
    }

    /// The most striking color of the home team's logo.
    func homeLogoColorHex() -> String? {
        guard let team = homeTeam, let image = LogoStore.shared.image(named: team.logoFileName) else { return nil }
        return LogoColor.dominantHex(of: image)
    }

    /// Applies one of the ready-made designs to the Game Day post of the current home team.
    func applyStarterLook(_ look: StarterLook) {
        guard template.kind == .gameDay else { return }
        let accent: String = homeLogoColorHex() ?? "#F26B21"
        resetDesign()
        var names = ItemStyle()
        var date  = ItemStyle()
        var time  = ItemStyle()
        var addr  = ItemStyle()
        var vs    = ItemStyle()
        var title = ItemStyle()
        switch look {
            case .plates:
                namesMode = .below
                names.fillHex = "#111111"; names.plateHex = "#FFFFFF"; names.skew = 0.25; names.plateWide = true
                names.uppercase = true; names.scale = 0.8
                date.plateHex = "#111111"; date.skew = 0.2; date.uppercase = true
                time.fillHex = "#111111"; time.plateHex = accent; time.skew = 0.2; time.uppercase = true
                vs.fillHex = accent; vs.uppercase = true
                addr.icon = "mappin.and.ellipse"; addr.uppercase = true; addr.tracking = 0.05
            case .clean:
                names.uppercase = true; names.tracking = 0.04; names.scale = 0.7
                date.icon = "calendar"; date.uppercase = true; date.tracking = 0.05
                time.icon = "clock"; time.uppercase = true; time.tracking = 0.05
                addr.icon = "mappin.and.ellipse"; addr.uppercase = true; addr.tracking = 0.08
                vs.uppercase = true; vs.rules = true
                title.fill2Hex = accent
            case .twoTone:
                names.uppercase = true; names.scale = 0.7
                date.rules = true; date.uppercase = true; date.tracking = 0.08
                time.rules = true; time.uppercase = true; time.tracking = 0.08
                addr.uppercase = true; addr.tracking = 0.12
                vs.fillHex = accent; vs.pill = true
                title.fill2Hex = accent; title.outline2 = true; title.shadow = true
        }
        setItemStyle(names, key: ItemKey.names)
        setItemStyle(date,  key: ItemKey.date)
        setItemStyle(time,  key: ItemKey.time)
        setItemStyle(addr,  key: ItemKey.address)
        setItemStyle(vs,    key: ItemKey.versus)
        setItemStyle(title, key: ItemKey.title)
    }

    // MARK: - Photo look (all kinds of post)

    var photoMono: Bool {
        get { looks[template.kind.rawValue]?.photoMono ?? false }
        set { looks[template.kind.rawValue, default: newLook].photoMono = newValue ? true : nil; LookStore.save(looks) }
    }

    /// Color tint over the photo (hex) and how strong it is. nil = no tint.
    var photoTintHex: String? {
        get { looks[template.kind.rawValue]?.photoTintHex }
        set {
            looks[template.kind.rawValue, default: newLook].photoTintHex = newValue
            if let newValue { looks[template.kind.rawValue, default: newLook].photoTintLastHex = newValue }
            LookStore.save(looks)
        }
    }

    /// The tint color to start with when the tint is switched on: the last one chosen for this kind of post.
    var photoTintLastHex: String? { looks[template.kind.rawValue]?.photoTintLastHex }

    var photoTintAmount: Double {
        get { looks[template.kind.rawValue]?.photoTintAmount ?? 0.6 }
        set { looks[template.kind.rawValue, default: newLook].photoTintAmount = newValue; LookStore.save(looks) }
    }

    /// Brightness of the photo, -1...1 (dark halls: raise it). Saved per kind of post.
    var photoBrightness: Double {
        get { looks[template.kind.rawValue]?.photoBrightness ?? 0 }
        set {
            let value: Double = min(max(newValue, -1), 1)
            looks[template.kind.rawValue, default: newLook].photoBrightness = abs(value) < 0.005 ? nil : value
            LookStore.save(looks)
        }
    }

    /// Noise reduction of the photo, 0...1 (high ISO). Saved per kind of post.
    var photoDenoise: Double {
        get { looks[template.kind.rawValue]?.photoDenoise ?? 0 }
        set {
            let value: Double = min(max(newValue, 0), 1)
            looks[template.kind.rawValue, default: newLook].photoDenoise = value < 0.005 ? nil : value
            LookStore.save(looks)
        }
    }

    /// Contrast of the photo, -1...1.
    var photoContrast: Double {
        get { looks[template.kind.rawValue]?.photoContrast ?? 0 }
        set {
            let value: Double = min(max(newValue, -1), 1)
            looks[template.kind.rawValue, default: newLook].photoContrast = abs(value) < 0.005 ? nil : value
            LookStore.save(looks)
        }
    }

    /// Color of the built-in overlay's gradient (hex). nil = black.
    var overlayHex: String? {
        get { looks[template.kind.rawValue]?.overlayHex }
        set {
            looks[template.kind.rawValue, default: newLook].overlayHex = newValue
            if let newValue { looks[template.kind.rawValue, default: newLook].overlayLastHex = newValue }
            LookStore.save(looks)
        }
    }

    /// The gradient color to start with when the colored gradient is switched on: the last one chosen.
    var overlayLastHex: String? { looks[template.kind.rawValue]?.overlayLastHex }

    /// Call after the address was edited, so it is stored for the home team.
    func saveAddress() {
        guard template.kind == .gameDay || !address.isEmpty else { return }
        guard gameDaySetups[setupKey]?.address != address else { return }
        gameDaySetups[setupKey, default: GameDaySetup()].address = address
        GameDaySetupStore.save(gameDaySetups)
    }

    // MARK: - Movable items (texts and the game day logo group)

    struct MoveItem: Identifiable {
        let target : MoveTarget
        let rect   : NormalizedRect
        /// Free rotation of the element in degrees (the selection frame turns with it).
        var angle  : Double = 0
        var id     : MoveTarget { target }
    }

    private func offsetKey(_ target: MoveTarget) -> String {
        // The stacked logo group has a different shape, so it keeps its own position
        var name = target == .logoGroup && logosVertical ? "logoGroupV" : target.rawValue
        switch target {
            case .homeLogo, .awayLogo, .homeScore, .awayScore, .divider:
                // Their shape depends on the arrangement, so each arrangement keeps its own positions
                if template.kind == .gameDay {
                    // Free game day logos start where the grouped layout (side by side or stacked) put them
                    name += logosVertical ? "|V" : "|H"
                } else {
                    name += "|\(orientation.rawValue)\(logosAboveActive ? "A" : "")"
                }
            default: break
        }
        return "\(format.rawValue)|\(name)"
    }

    func offset(for target: MoveTarget) -> SlotOffset {
        if template.kind == .gameDay {
            return gameDaySetups[setupKey]?.offsets[offsetKey(target)] ?? SlotOffset()
        }
        return textOffsets["\(template.kind.rawValue)|\(offsetKey(target))"] ?? SlotOffset()
    }

    /// Bounding box of everything that moves together, in 0...1 canvas coordinates.
    private func unionRect(of target: MoveTarget, in slots: [Slot]) -> CGRect? {
        let isGameDay = template.kind == .gameDay
        var result: CGRect?
        for slot in slots where slot.kind.moveTarget(isGameDay: isGameDay, freeLogos: freeLogos) == target {
            let r = CGRect(x: slot.rect.x, y: slot.rect.y, width: slot.rect.width, height: slot.rect.height)
            result = result.map { $0.union(r) } ?? r
        }
        return result
    }

    /// Things that exist in the current layout (what is switched off has no slot and no frame).
    var movableItems: [MoveItem] {
        guard let slots = variant?.slots else { return [] }
        return MoveTarget.allCases.compactMap { target in
            guard let r = unionRect(of: target, in: slots) else { return nil }
            // Only an element of one slot has an angle; a group (e.g. both logos) stays upright
            let isGameDay: Bool = template.kind == .gameDay
            let members: [Slot] = slots.filter { (slot: Slot) -> Bool in
                slot.kind.moveTarget(isGameDay: isGameDay, freeLogos: freeLogos) == target
            }
            let angle: Double = members.count == 1 ? (members[0].style.angle ?? 0) : 0
            return MoveItem(target: target,
                            rect: NormalizedRect(x: r.minX, y: r.minY, width: r.width, height: r.height),
                            angle: angle)
        }
    }

    /// The selected item, if it exists in the current layout.
    var selectedItem: MoveItem? { movableItems.first { $0.target == selectedTarget } }

    /// Moves the selected item by whole steps (a grid cell, or half a percent without grid). No snapping,
    /// so a step can never get stuck on a guide.
    func nudge(dx: Int, dy: Int) {
        let targets: Set<MoveTarget> = selectionSet
        guard !targets.isEmpty, let slots = baseVariant?.slots else { return }
        let step: Double  = gridOn ? gridStep : 0.005
        let stepY: Double = step * Double(format.size.width / format.size.height)
        for target in targets {
            guard let r = unionRect(of: target, in: slots) else { continue }
            var o: SlotOffset = offset(for: target)
            o.dx += Double(dx) * step
            o.dy += Double(dy) * stepY
            o = clamped(o, rect: r, target: target)
            store(o, for: target)
        }
        commitOffsets()
    }

    private func store(_ o: SlotOffset, for target: MoveTarget) {
        if template.kind == .gameDay {
            gameDaySetups[setupKey, default: GameDaySetup()].offsets[offsetKey(target)] = o
        } else {
            textOffsets["\(template.kind.rawValue)|\(offsetKey(target))"] = o
        }
    }

    /// Puts one item back to its default position.
    func resetOffset(for target: MoveTarget) {
        if template.kind == .gameDay {
            gameDaySetups[setupKey]?.offsets[offsetKey(target)] = nil
        } else {
            textOffsets["\(template.kind.rawValue)|\(offsetKey(target))"] = nil
        }
        commitOffsets()
    }

    /// Dragging moves items only if the user switched to that mode and there is something to move.
    var textEditing: Bool { movingTexts && !movableItems.isEmpty }

    /// A text keeps its center on the canvas, the logo group stays fully on it. Not-a-number becomes 0.
    private func clamped(_ offset: SlotOffset, rect r: CGRect, target: MoveTarget) -> SlotOffset {
        var o = offset
        if !o.dx.isFinite { o.dx = 0 }
        if !o.dy.isFinite { o.dy = 0 }
        if target == .logoGroup || target == .sponsor || target == .sponsor2 || target == .homeLogo || target == .awayLogo {
            o.dx = min(max(o.dx, -r.minX), 1 - r.maxX)
            o.dy = min(max(o.dy, -r.minY), 1 - r.maxY)
        } else {
            o.dx = min(max(o.dx, 0.05 - r.midX), 0.95 - r.midX)
            o.dy = min(max(o.dy, 0.03 - r.midY), 0.97 - r.midY)
        }
        return o
    }

    /// Size of the title at "100 %" of its slider compared with the same title in a halftime post (the reference:
    /// 5 % of the canvas height times 0.85). Every kind of post and layout draws its title from a frame of its own
    /// height, so without this the same percentage gave different sizes. 1 = like the reference.
    var titleSizeUnit: Double {
        guard let slot = baseVariant?.slots.first(where: { (entry: Slot) -> Bool in entry.kind == .title }) else { return 1.0 }
        let canvas: CGSize = format.size
        let drawn: CGFloat = CGFloat(slot.rect.height) * canvas.height * CGFloat(slot.style.fontScale)
        let reference: CGFloat = canvas.height * 0.05 * 0.85
        guard reference > 0 else { return 1.0 }
        return max(0.05, Double(drawn / reference))
    }

    /// Moves a text (its center stays on the canvas) or the logo group (it stays fully on the canvas).
    func setOffset(_ offset: SlotOffset, for target: MoveTarget) {
        guard let slots = baseVariant?.slots, let r = unionRect(of: target, in: slots) else { return }
        var o = clamped(offset, rect: r, target: target)
        o = snapped(o, rect: r, block: isBlock(target), excluding: [target])
        o = clamped(o, rect: r, target: target)
        store(o, for: target)
    }

    /// Snaps an offset of `r` to the canvas middle, other items, the safe zone and the grid, and shows the guides.
    /// `r` is the frame without the offset: one item, or the bounding box of a group (then `block` is false, so only
    /// its middle lines up, and `excluding` holds all members).
    fileprivate func snapped(_ offset: SlotOffset, rect r: CGRect, block: Bool, excluding: Set<MoveTarget>) -> SlotOffset {
        var o: SlotOffset = offset
        // Snap to the middle of the canvas when close (2.5 % of its width/height)
        let threshold = 0.025
        var guide = SnapGuide()
        if abs(r.midX + o.dx - 0.5) < threshold { o.dx = 0.5 - r.midX; guide.vertical   = true }
        if abs(r.midY + o.dy - 0.5) < threshold { o.dy = 0.5 - r.midY; guide.horizontal = true }

        // Line up with the other items (centers; edges too if both are logos): snap and show a line
        let moved  = r.offsetBy(dx: o.dx, dy: o.dy)
        let others = movableItems.filter { !excluding.contains($0.target) && !snapIgnore.contains($0.target) }
        if !guide.vertical, let hit = alignment(of: moved, block: block, among: others, axis: .x) {
            o.dx += hit.delta
            guide.linesX = [hit.line]
        }
        if !guide.horizontal, let hit = alignment(of: moved, block: block, among: others, axis: .y) {
            o.dy += hit.delta
            guide.linesY = [hit.line]
        }

        // Safe zone (only while it is shown): the edges of the item snap to the inside of the zone
        let aligned: CGRect = r.offsetBy(dx: o.dx, dy: o.dy)
        if !guide.vertical, guide.linesX.isEmpty, let hit = safeZoneSnap(aligned, axis: .x) {
            o.dx += hit.delta
            guide.safeX = [hit.line]
        }
        if !guide.horizontal, guide.linesY.isEmpty, let hit = safeZoneSnap(aligned, axis: .y) {
            o.dy += hit.delta
            guide.safeY = [hit.line]
        }

        // Grid: blocks snap with an edge or their center, texts and scores with their center
        if gridOn {
            let m2: CGRect = r.offsetBy(dx: o.dx, dy: o.dy)
            let stepX: Double = gridStep
            let stepY: Double = gridStep * Double(format.size.width / format.size.height)
            if !guide.vertical, guide.linesX.isEmpty, guide.safeX.isEmpty,
               let hit = gridSnap(block ? [m2.minX, m2.midX, m2.maxX] : [m2.midX], step: stepX) {
                o.dx += hit.delta
                guide.linesX = [hit.line]
            }
            if !guide.horizontal, guide.linesY.isEmpty, guide.safeY.isEmpty,
               let hit = gridSnap(block ? [m2.minY, m2.midY, m2.maxY] : [m2.midY], step: stepY) {
                o.dy += hit.delta
                guide.linesY = [hit.line]
            }
        }
        if (guide.vertical && !snapGuide.vertical) || (guide.horizontal && !snapGuide.horizontal)
            || (!guide.linesX.isEmpty && guide.linesX != snapGuide.linesX)
            || (!guide.linesY.isEmpty && guide.linesY != snapGuide.linesY)
            || (!guide.safeX.isEmpty && guide.safeX != snapGuide.safeX)
            || (!guide.safeY.isEmpty && guide.safeY != snapGuide.safeY) {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        if guide != snapGuide { snapGuide = guide }
        return o
    }

    private enum Axis { case x, y }

    /// The edge of the safe zone that is closest to an edge of `moved` (within 1.5 % of the canvas). Only for an
    /// item that fits into the zone on that axis; nothing if the safe zone is off or has no inset on that axis.
    private func safeZoneSnap(_ moved: CGRect, axis: Axis) -> (delta: Double, line: Double)? {
        guard safeZoneOn, let window = format.safeWindow else { return nil }
        let low: Double  = axis == .x ? window.minX : window.minY
        let high: Double = axis == .x ? window.maxX : window.maxY
        guard high - low < 0.999 else { return nil }
        let first: Double = axis == .x ? moved.minX : moved.minY
        let last: Double  = axis == .x ? moved.maxX : moved.maxY
        guard last - first <= high - low else { return nil }
        let pairs: [(Double, Double)] = [(first, low), (last, high)]
        var best: (delta: Double, line: Double)?
        for pair in pairs {
            let d: Double = pair.1 - pair.0
            if abs(d) < 0.015, best == nil || abs(d) < abs(best!.delta) { best = (d, pair.1) }
        }
        return best
    }

    /// The nearest grid line for any of the values (closer than 40 % of a cell, at most 1.2 % of the canvas).
    private func gridSnap(_ values: [Double], step: Double) -> (delta: Double, line: Double)? {
        guard step > 0 else { return nil }
        let limit: Double = min(0.012, step * 0.4)
        var best: (delta: Double, line: Double)?
        for v in values {
            let line: Double = (v / step).rounded() * step
            let d: Double = line - v
            if abs(d) < limit, best == nil || abs(d) < abs(best!.delta) { best = (d, line) }
        }
        return best
    }

    /// Logos and the logo group are blocks whose edges are meaningful; texts and scores only line up by their centers.
    private func isBlock(_ target: MoveTarget) -> Bool {
        target == .homeLogo || target == .awayLogo || target == .logoGroup || target == .sponsor || target == .sponsor2
    }

    /// The nearest alignment of `moved` with one of the other items on an axis (within 1.5 % of the canvas):
    /// center with center, and edge with edge when both are blocks. Returns the shift and the line to draw.
    private func alignment(of moved: CGRect, block: Bool, among others: [MoveItem], axis: Axis) -> (delta: Double, line: Double)? {
        func values(_ r: CGRect, edges: Bool) -> [Double] {
            switch axis {
                case .x: return edges ? [r.minX, r.midX, r.maxX] : [r.midX]
                case .y: return edges ? [r.minY, r.midY, r.maxY] : [r.midY]
            }
        }
        var best: (delta: Double, line: Double)?
        for item in others {
            let r     = CGRect(x: item.rect.x, y: item.rect.y, width: item.rect.width, height: item.rect.height)
            let edges = block && isBlock(item.target)
            let mine  = values(moved, edges: edges)
            let theirs = values(r, edges: edges)
            for (i, m) in mine.enumerated() {
                for (j, t) in theirs.enumerated() {
                    // Without edges both lists hold one value; with edges only like with like (min-min, mid-mid, max-max)
                    if edges && i != j { continue }
                    let d = t - m
                    if abs(d) < 0.015, best == nil || abs(d) < abs(best!.delta) { best = (d, t) }
                }
            }
        }
        return best
    }

    /// Call when a drag starts: shows the guides if the item is already centered, without a haptic tick.
    func beginMove(_ target: MoveTarget) {
        guard let slots = baseVariant?.slots, let r = unionRect(of: target, in: slots) else { return }
        let o = offset(for: target)
        snapGuide = SnapGuide(vertical: abs(r.midX + o.dx - 0.5) < 0.001, horizontal: abs(r.midY + o.dy - 0.5) < 0.001)
    }

    /// Call when a drag ends.
    func endMove() { snapGuide = SnapGuide(); snapIgnore = [] }

    func commitOffsets() {
        if template.kind == .gameDay {
            GameDaySetupStore.save(gameDaySetups)
        } else {
            TextLayoutStore.save(textOffsets)
        }
    }

    /// Puts everything of the current post kind and format back to its default position.
    func resetOffsets() {
        let prefix = "\(format.rawValue)|"
        if template.kind == .gameDay {
            gameDaySetups[setupKey]?.offsets = gameDaySetups[setupKey]?.offsets.filter { !$0.key.hasPrefix(prefix) } ?? [:]
        } else {
            let full = "\(template.kind.rawValue)|\(prefix)"
            textOffsets = textOffsets.filter { !$0.key.hasPrefix(full) }
        }
        commitOffsets()
    }

    func selectMask(_ choice: MaskChoice) {
        // An overlay brings its own format, arrangement and box: the moved texts follow it
        let before: CarryState? = template.kind == .gameDay ? nil : captureCarryState()
        let hadOverlay: Bool = customMask != nil
        maskChoice = choice
        applyMaskFormat()
        // Without an overlay the default frame is 1080x1350 again (the overlay's format only applied to the overlay)
        if hadOverlay && customMask == nil && template.variant(for: .portrait4x5) != nil { format = .portrait4x5 }
        clampTransform()
        if let before { carryOffsets(from: before) }
    }

    /// Where the moved items of the current layout are (center, canvas coordinates) and the box they span.
    private struct CarryState {
        var centers : [MoveTarget: CGPoint]
        var content : CGRect
    }

    private func captureCarryState() -> CarryState? {
        guard let slots = baseVariant?.slots else { return nil }
        var centers: [MoveTarget: CGPoint] = [:]
        var content: CGRect?
        var moved: Bool = false
        for target in MoveTarget.allCases {
            guard let r = unionRect(of: target, in: slots) else { continue }
            content = content.map { $0.union(r) } ?? r
            let o: SlotOffset = clamped(offset(for: target), rect: r, target: target)
            if o.dx != 0 || o.dy != 0 { moved = true }
            centers[target] = CGPoint(x: r.midX + o.dx, y: r.midY + o.dy)
        }
        guard moved, let box = content, box.width > 0, box.height > 0 else { return nil }
        return CarryState(centers: centers, content: box)
    }

    /// Keeps the relative position of every moved item inside the content box when the layout changes (another
    /// overlay: other format, arrangement or box). Items that already have a position in the new layout keep it.
    private func carryOffsets(from old: CarryState) {
        guard let slots = baseVariant?.slots else { return }
        var rects: [MoveTarget: CGRect] = [:]
        var content: CGRect?
        for target in MoveTarget.allCases {
            guard let r = unionRect(of: target, in: slots) else { continue }
            rects[target] = r
            content = content.map { $0.union(r) } ?? r
        }
        guard let box = content, box.width > 0, box.height > 0 else { return }
        for (target, r) in rects {
            guard let center = old.centers[target] else { continue }
            let key: String = "\(template.kind.rawValue)|\(offsetKey(target))"
            if textOffsets[key] != nil { continue }
            let relX: Double = Double((center.x - old.content.minX) / old.content.width)
            let relY: Double = Double((center.y - old.content.minY) / old.content.height)
            let wantX: Double = Double(box.minX) + relX * Double(box.width)
            let wantY: Double = Double(box.minY) + relY * Double(box.height)
            var o: SlotOffset = SlotOffset(dx: wantX - Double(r.midX), dy: wantY - Double(r.midY))
            o = clamped(o, rect: r, target: target)
            if abs(o.dx) < 0.0005 && abs(o.dy) < 0.0005 { continue }
            textOffsets[key] = o
        }
        commitOffsets()
    }

    /// Re-reads the overlays from the library (renamed, box changed, deleted ...).
    func refreshMasks(_ items: [MaskItem]) {
        var changed = false
        for key in Array(looks.keys) {
            guard let look = looks[key], case .custom(let ref) = look.mask else { continue }
            if let item = items.first(where: { $0.id == ref.id }) {
                let updated = MaskRef(item)
                if updated != ref {
                    looks[key]?.mask = .custom(updated)
                    changed = true
                }
            } else if !MaskStore.shared.exists(ref.fileName) {
                // Deleted in the Library (checked by file, so an empty list while SwiftData is
                // still loading can never reset a saved choice).
                looks[key]?.mask = .builtIn
                changed = true
            }
        }
        if changed {
            LookStore.save(looks)
            applyMaskFormat()
            clampTransform()
        }
    }

    private func applyMaskFormat() {
        if let mask = customMask, template.variant(for: mask.format) != nil {
            format = mask.format
        } else if template.variant(for: format) == nil, let first = template.formats.first {
            format = first
        }
    }

    // MARK: - Photo

    /// Photo of the currently selected template kind (with noise reduction, when it is switched on and calculated).
    var photo: UIImage? {
        guard let state = photoStates[template.kind] else { return nil }
        if photoDenoise > 0.004, let cached = denoised[template.kind], cached.source == ObjectIdentifier(state.image) {
            return cached.image
        }
        return state.image
    }

    // MARK: - Noise reduction

    private struct DenoisedPhoto {
        let source   : ObjectIdentifier
        let strength : Double
        let image    : UIImage
    }

    /// Photos with noise reduction, per kind of post. The stored photo itself is never changed.
    private var denoised: [TemplateKind: DenoisedPhoto] = [:]
    @ObservationIgnored private var denoiseTask: Task<Void, Never>?

    /// Changes whenever the noise reduction has to be calculated again (other photo, other kind, other strength).
    struct DenoiseToken: Equatable {
        let kind     : TemplateKind
        let source   : ObjectIdentifier?
        let strength : Double
    }

    var denoiseToken: DenoiseToken {
        let source: ObjectIdentifier? = photoStates[template.kind].map { (state: PhotoState) -> ObjectIdentifier in ObjectIdentifier(state.image) }
        return DenoiseToken(kind: template.kind, source: source, strength: photoDenoise)
    }

    /// Calculates the noise reduction in the background (after a short pause, so dragging the slider stays smooth).
    func refreshDenoise() {
        denoiseTask?.cancel()
        let kind: TemplateKind = template.kind
        let strength: Double = photoDenoise
        guard let state = photoStates[kind], strength > 0.004 else {
            denoised[kind] = nil
            return
        }
        let source: UIImage = state.image
        let sourceID: ObjectIdentifier = ObjectIdentifier(source)
        if let cached = denoised[kind], cached.source == sourceID, abs(cached.strength - strength) < 0.001 { return }
        denoiseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            if Task.isCancelled { return }
            let result: UIImage? = await Task.detached(priority: .userInitiated) { () -> UIImage? in
                PhotoDenoise.apply(source, strength: strength)
            }.value
            if Task.isCancelled { return }
            guard let self, let result else { return }
            self.denoised[kind] = DenoisedPhoto(source: sourceID, strength: strength, image: result)
        }
    }

    /// Before saving: makes sure the photo has exactly the chosen noise reduction (waits for nothing, calculates now).
    func ensureDenoised() {
        let kind: TemplateKind = template.kind
        let strength: Double = photoDenoise
        guard let state = photoStates[kind], strength > 0.004 else { return }
        let sourceID: ObjectIdentifier = ObjectIdentifier(state.image)
        if let cached = denoised[kind], cached.source == sourceID, abs(cached.strength - strength) < 0.001 { return }
        denoiseTask?.cancel()
        if let result: UIImage = PhotoDenoise.apply(state.image, strength: strength) {
            denoised[kind] = DenoisedPhoto(source: sourceID, strength: strength, image: result)
        }
    }

    /// Zoom/pan of the photo of the currently selected template kind.
    var transform: PhotoTransform {
        get { photoStates[template.kind]?.transform ?? PhotoTransform() }
        set { photoStates[template.kind]?.transform = newValue }
    }

    var photoFrame: CGRect? {
        guard let photo else { return nil }
        return transform.frame(photoSize: photo.size, canvas: format.size)
    }

    func select(template newTemplate: Template) {
        template = newTemplate
        applyMaskFormat()
        clampTransform()
    }

    /// ISO of the photo of each kind of post, as far as the file said (not saved across launches).
    private var isoByKind: [TemplateKind: Int] = [:]

    /// ISO of the photo of the current kind of post.
    var photoISO: Int? { isoByKind[template.kind] }

    /// Counts the photos that were loaded (a new photo shows the move hint).
    var photoLoadCount: Int = 0

    /// Sets (or removes, with nil) the photo of the current template kind.
    func setPhoto(_ image: UIImage?, iso: Int? = nil) {
        let kind = template.kind
        isoByKind[kind] = image == nil ? nil : iso
        guard let image else {
            photoStates[kind] = nil
            if kind == .gameDay {
                if let team = homeTeam { GameDayPhotoStore.shared.delete(for: team.id) }
            } else {
                SessionPhotoStore.shared.delete(kind: kind)
            }
            return
        }
        photoStates[kind] = PhotoState(image: image)
        photoLoadCount += 1
        if kind == .gameDay {
            if let team = homeTeam { GameDayPhotoStore.shared.save(image: image, transform: PhotoTransform(), for: team.id) }
        } else {
            SessionPhotoStore.shared.save(image: image, transform: PhotoTransform(), kind: kind)
        }
    }

    /// Chooses the home team. The game day photo follows the team:
    /// - the team has a stored game day photo -> it is loaded,
    /// - no stored photo, but one was picked before any team was chosen -> it is stored for this team,
    /// - otherwise the game day photo is cleared (it belonged to another team).
    func selectHomeTeam(_ team: TeamRef?) {
        let previous = homeTeam
        homeTeam = team
        if !LeagueScope.storageFrozen { UserDefaults.standard.set(team?.id.uuidString, forKey: Self.homeTeamKey) }
        guard let team else { return }

        // Layout and address of the game day post follow the team, like its photo
        let key = team.id.uuidString
        if let setup = gameDaySetups[key] {
            address = setup.address
        } else if previous == nil {
            var setup     = gameDaySetups["none"] ?? GameDaySetup()
            setup.address = address
            gameDaySetups[key] = setup
            GameDaySetupStore.save(gameDaySetups)
        } else {
            address = ""
        }

        if let stored = GameDayPhotoStore.shared.load(for: team.id) {
            photoStates[.gameDay] = PhotoState(image: stored.image, transform: stored.transform)
        } else if previous == nil, let current = photoStates[.gameDay] {
            GameDayPhotoStore.shared.save(image: current.image, transform: current.transform, for: team.id)
        } else {
            photoStates[.gameDay] = nil
        }
    }

    // MARK: - Remember the teams

    private static var homeTeamKey: String { LeagueScope.key("ScorePost.homeTeamID") }
    private static var awayTeamKey: String { LeagueScope.key("ScorePost.awayTeamID") }

    func selectAwayTeam(_ team: TeamRef?) {
        awayTeam = team
        if !LeagueScope.storageFrozen { UserDefaults.standard.set(team?.id.uuidString, forKey: Self.awayTeamKey) }
    }

    /// Puts back the teams of the last session (call when the app starts and when the team list loads).
    /// A home team that is already chosen is never replaced.
    func restoreTeams(_ teams: [Team]) {
        // The league can be changed in the Library tab before the editor has followed: never mix the settings of
        // two leagues (selectHomeTeam writes to the stores of the active league).
        guard leagueID == LeagueScope.current else { return }
        func stored(_ key: String) -> Team? {
            guard let text = UserDefaults.standard.string(forKey: key), let id = UUID(uuidString: text) else { return nil }
            return teams.first { $0.id == id }
        }
        if homeTeam == nil, let team = stored(Self.homeTeamKey) { selectHomeTeam(TeamRef(team)) }
        if awayTeam == nil, let team = stored(Self.awayTeamKey) { awayTeam = TeamRef(team) }
    }

    /// The chosen teams are copies (TeamRef). Call when a team was renamed or got a new logo or city in the
    /// library, so the Match view shows the current data.
    func refreshTeams(_ teams: [Team]) {
        if let home = homeTeam, let team = teams.first(where: { $0.id == home.id }) {
            let fresh = TeamRef(team)
            if fresh != home { homeTeam = fresh }
        }
        if let away = awayTeam, let team = teams.first(where: { $0.id == away.id }) {
            let fresh = TeamRef(team)
            if fresh != away { awayTeam = fresh }
        }
    }

    func clampTransform() {
        guard let photo else { return }
        transform = transform.clamped(photoSize: photo.size, canvas: format.size)
    }

    /// Call when a zoom/pan change is finished. Keeps the stored framing up to date.
    func commitTransform() {
        guard photo != nil else { return }
        if template.kind == .gameDay {
            if let team = homeTeam { GameDayPhotoStore.shared.save(transform: transform, for: team.id) }
        } else {
            SessionPhotoStore.shared.save(transform: transform, kind: template.kind)
        }
    }
}


// MARK: - Undo, saved looks, copying a style, quick actions

extension EditorProject {
    fileprivate var currentSnapshot: StyleSnapshot {
        StyleSnapshot(looks: looks, textOffsets: textOffsets, gameDaySetups: gameDaySetups)
    }

    /// Called whenever the look changes. Changes that follow each other within 0.6 s count as one step.
    fileprivate func noteStyleChange(before: StyleSnapshot) {
        guard !applyingHistory else { return }
        if burstStart == nil { burstStart = before }
        historyTask?.cancel()
        historyTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            self?.flushHistory()
        }
    }

    /// Closes the running series of changes and makes it one undo step.
    func flushHistory() {
        guard let start = burstStart else { return }
        burstStart = nil
        historyTask = nil
        if start != currentSnapshot {
            undoStack.append(start)
            if undoStack.count > 60 { undoStack.removeFirst() }
            redoStack.removeAll()
        }
    }

    func undo() {
        flushHistory()
        guard let previous = undoStack.popLast() else { return }
        redoStack.append(currentSnapshot)
        restore(previous)
    }

    func redo() {
        flushHistory()
        guard let next = redoStack.popLast() else { return }
        undoStack.append(currentSnapshot)
        restore(next)
    }

    private func restore(_ snapshot: StyleSnapshot) {
        applyingHistory = true
        looks         = snapshot.looks
        textOffsets   = snapshot.textOffsets
        gameDaySetups = snapshot.gameDaySetups
        applyingHistory = false
        LookStore.save(looks)
        TextLayoutStore.save(textOffsets)
        GameDaySetupStore.save(gameDaySetups)
        applyMaskFormat()
        clampTransform()
    }

    // MARK: Saved looks

    /// Saves the look of the current kind of post under a name.
    func saveCurrentLook(named name: String) {
        let kind: String = template.kind.rawValue
        var entry: SavedLook = SavedLook(name: name, kind: kind, look: looks[kind] ?? newLook)
        entry.look.title      = nil
        entry.look.sponsorID  = nil
        entry.look.sponsor2ID = nil
        let prefix: String = "\(kind)|"
        entry.offsets = textOffsets.filter { $0.key.hasPrefix(prefix) }
        if template.kind == .gameDay, var setup = gameDaySetups[setupKey] {
            setup.address    = ""
            setup.extraTexts = nil
            setup.extraOn    = nil
            setup.dateText   = nil
            setup.timeText   = nil
            entry.setup = setup
        }
        savedLooks.append(entry)
        SavedLookStore.save(savedLooks)
    }

    func deleteSavedLook(_ entry: SavedLook) {
        savedLooks.removeAll { $0.id == entry.id }
        SavedLookStore.save(savedLooks)
    }

    /// Puts a saved look on the current post (only a look of the same kind of post fits).
    func applySavedLook(_ entry: SavedLook) {
        guard entry.kind == template.kind.rawValue else { return }
        let kind: String = entry.kind
        var look: KindLook = entry.look
        let current: KindLook? = looks[kind]
        look.title      = current?.title
        look.sponsorID  = current?.sponsorID
        look.sponsor2ID = current?.sponsor2ID
        looks[kind] = look
        LookStore.save(looks)

        let prefix: String = "\(kind)|"
        var kept: [String: SlotOffset] = textOffsets.filter { !$0.key.hasPrefix(prefix) }
        for (offsetKey, value) in entry.offsets { kept[offsetKey] = value }
        textOffsets = kept
        TextLayoutStore.save(textOffsets)

        if template.kind == .gameDay, let saved = entry.setup {
            var setup: GameDaySetup = gameDaySetups[setupKey] ?? GameDaySetup()
            setup.logosVertical = saved.logosVertical
            setup.logosFree     = saved.logosFree
            setup.freeVersus    = saved.freeVersus
            setup.styles        = saved.styles
            setup.namesMode     = saved.namesMode
            setup.versusMode    = saved.versusMode
            setup.versusCustom  = saved.versusCustom
            setup.offsets       = saved.offsets
            gameDaySetups[setupKey] = setup
            GameDaySetupStore.save(gameDaySetups)
        }
        applyMaskFormat()
        clampTransform()
    }

    /// Copies colors, fonts, sizes, glow, overlay and photo look of this post to another kind of post.
    func copyStyle(to target: TemplateKind) {
        let from: String = template.kind.rawValue
        let to: String = target.rawValue
        guard from != to, let source = looks[from] else { return }
        var dest: KindLook = looks[to] ?? KindLook()
        if looks[to] == nil { dest.orientation = target == .player ? .verticalLeft : .horizontal }
        dest.text            = source.text
        dest.dim             = source.dim
        dest.overlayHex      = source.overlayHex
        dest.photoMono       = source.photoMono
        dest.photoTintHex    = source.photoTintHex
        dest.photoTintAmount = source.photoTintAmount
        dest.photoTintLastHex = source.photoTintLastHex
        dest.overlayLastHex   = source.overlayLastHex
        looks[to] = dest
        LookStore.save(looks)
    }

    /// Halftime and final have the same elements, so they can also exchange their layout.
    var canCopyLayout: Bool { template.kind == .halftime || template.kind == .final }

    /// Like `copyStyle`, and also the layout: arrangement, logo sizes, separator, sponsor sizes, overlay, groups and the
    /// positions of all elements. Only between halftime and final (same elements). Title text, teams, scores and the
    /// sponsors themselves stay as they are on the target.
    func copyStyleAndLayout(to target: TemplateKind) {
        let isPair: Bool = (template.kind == .halftime && target == .final) || (template.kind == .final && target == .halftime)
        guard isPair else { return }
        let from: String = template.kind.rawValue
        let to: String   = target.rawValue
        copyStyle(to: target)

        let source: KindLook = looks[from] ?? KindLook()
        var dest: KindLook   = looks[to] ?? KindLook()
        dest.mask          = source.mask
        dest.orientation   = source.orientation
        dest.separator     = source.separator
        dest.showLogos     = source.showLogos
        dest.logoSize      = source.logoSize
        dest.homeLogoScale = source.homeLogoScale
        dest.awayLogoScale = source.awayLogoScale
        dest.showTitle     = source.showTitle
        dest.sponsorScale  = source.sponsorScale
        dest.sponsor2Scale = source.sponsor2Scale
        dest.logosAbove    = source.logosAbove
        looks[to] = dest
        LookStore.save(looks)

        let fromPrefix: String = "\(from)|"
        let toPrefix: String   = "\(to)|"
        var offsets: [String: SlotOffset] = textOffsets.filter { (entry: (key: String, value: SlotOffset)) -> Bool in
            !entry.key.hasPrefix(toPrefix)
        }
        for (key, value) in textOffsets where key.hasPrefix(fromPrefix) {
            offsets[toPrefix + String(key.dropFirst(fromPrefix.count))] = value
        }
        textOffsets = offsets
        TextLayoutStore.save(textOffsets)
        groupsByKind[to] = groupsByKind[from]
    }

    // MARK: Quick actions

    /// Home and away swap places: teams and scores.
    func swapTeams() {
        guard template.kind == .halftime || template.kind == .final else { return }
        let home: TeamRef? = homeTeam
        let away: TeamRef? = awayTeam
        let homePoints: Int = homeScore
        let awayPoints: Int = awayScore
        selectHomeTeam(away)
        selectAwayTeam(home)
        homeScore = awayPoints
        awayScore = homePoints
    }

    /// Halftime done: the final post starts with the same teams, the same score and (if it has none) the same photo.
    func continueAsFinal() {
        guard template.kind == .halftime,
              let target = TemplateStore.shared.templates.first(where: { (item: Template) -> Bool in item.kind == .final }) else { return }
        scores[TemplateKind.final.rawValue] = scores[TemplateKind.halftime.rawValue] ?? ScorePair()
        ScoreStore.save(scores)
        if photoStates[.final] == nil, let state = photoStates[.halftime] {
            photoStates[.final] = state
            SessionPhotoStore.shared.save(image: state.image, transform: state.transform, kind: .final)
        }
        select(template: target)
    }
}



// MARK: - Several items: select, move together, align, distribute, group

enum ItemGroupStore {
    private static var key: String { LeagueScope.key("ScorePost.itemGroups") }

    static func load() -> [String: [[MoveTarget]]] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let result = try? JSONDecoder().decode([String: [[MoveTarget]]].self, from: data) else { return [:] }
        return result
    }

    static func save(_ groups: [String: [[MoveTarget]]]) {
        guard !LeagueScope.storageFrozen else { return }
        if let data = try? JSONEncoder().encode(groups) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}


enum AlignEdge {
    case left, centerX, right, top, centerY, bottom
}


extension EditorProject {

    /// The groups of the current kind of post.
    var groups: [[MoveTarget]] { groupsByKind[template.kind.rawValue] ?? [] }

    /// The item itself, or all items of its group.
    func groupMembers(of target: MoveTarget) -> Set<MoveTarget> {
        for members in groups where members.contains(target) { return Set(members) }
        return [target]
    }

    /// Everything that is selected: the tapped item, the extra selection and the groups they belong to
    /// (only what exists in the current layout).
    var selectionSet: Set<MoveTarget> {
        var chosen: Set<MoveTarget> = multiSelection
        if let primary = selectedTarget { chosen.insert(primary) }
        guard !chosen.isEmpty else { return [] }
        var result: Set<MoveTarget> = []
        for target in chosen { result.formUnion(groupMembers(of: target)) }
        let existing: Set<MoveTarget> = Set(movableItems.map { (item: MoveItem) -> MoveTarget in item.target })
        return result.intersection(existing)
    }

    /// The selection is exactly one group.
    var selectionIsGroup: Bool {
        let set: Set<MoveTarget> = selectionSet
        return set.count > 1 && groups.contains { (members: [MoveTarget]) -> Bool in Set(members) == set }
    }

    /// Multi-select mode: adds the item (and its group) to the selection, or removes it again.
    func toggleSelection(_ target: MoveTarget) {
        let members: Set<MoveTarget> = groupMembers(of: target)
        var explicit: Set<MoveTarget> = multiSelection
        if let primary = selectedTarget { explicit.insert(primary) }
        if !explicit.isDisjoint(with: members) {
            explicit.subtract(members)
        } else {
            explicit.formUnion(members)
        }
        keepMultiSelection = true
        if explicit.contains(target) {
            selectedTarget = target
        } else {
            selectedTarget = explicit.sorted { (a: MoveTarget, b: MoveTarget) -> Bool in a.rawValue < b.rawValue }.first
        }
        multiSelection = selectedTarget == nil ? [] : explicit.subtracting([selectedTarget!])
        keepMultiSelection = false
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Moves all selected items by the same distance. The dragged one snaps to guides, the others follow it.
    func moveSelection(primary: MoveTarget, bases: [MoveTarget: SlotOffset], dx: Double, dy: Double) {
        guard let primaryBase = bases[primary] else { return }
        // One item: as before
        guard bases.count > 1, let slots = baseVariant?.slots else {
            var o: SlotOffset = primaryBase
            o.dx += dx
            o.dy += dy
            setOffset(o, for: primary)
            return
        }
        snapIgnore = Set(bases.keys)

        // The group snaps as a whole: the guides and the grid use the middle of its bounding box
        var box: CGRect?
        for (target, base) in bases {
            guard let r = unionRect(of: target, in: slots) else { continue }
            let placed: CGRect = r.offsetBy(dx: base.dx, dy: base.dy)
            box = box.map { (current: CGRect) -> CGRect in current.union(placed) } ?? placed
        }
        var move: SlotOffset = SlotOffset(dx: dx, dy: dy)
        if let box { move = snapped(move, rect: box, block: false, excluding: Set(bases.keys)) }

        // Nobody may leave the canvas: the whole group stops at the first item that would
        for (target, base) in bases {
            guard let r = unionRect(of: target, in: slots) else { continue }
            var q: SlotOffset = base
            q.dx += move.dx
            q.dy += move.dy
            let fit: SlotOffset = clamped(q, rect: r, target: target)
            if abs(fit.dx - base.dx) < abs(move.dx) { move.dx = fit.dx - base.dx }
            if abs(fit.dy - base.dy) < abs(move.dy) { move.dy = fit.dy - base.dy }
        }
        for (target, base) in bases {
            var q: SlotOffset = base
            q.dx += move.dx
            q.dy += move.dy
            store(q, for: target)
        }
    }

    /// Current frames (with their offsets) of the selected items.
    private func selectedFrames() -> [(target: MoveTarget, rect: CGRect)] {
        let set: Set<MoveTarget> = selectionSet
        var result: [(target: MoveTarget, rect: CGRect)] = []
        for item in movableItems where set.contains(item.target) {
            result.append((target: item.target, rect: CGRect(x: item.rect.x, y: item.rect.y, width: item.rect.width, height: item.rect.height)))
        }
        return result
    }

    private func shift(_ target: MoveTarget, dx: Double, dy: Double) {
        guard let slots = baseVariant?.slots, let r = unionRect(of: target, in: slots) else { return }
        var o: SlotOffset = offset(for: target)
        o.dx += dx
        o.dy += dy
        store(clamped(o, rect: r, target: target), for: target)
    }

    /// Lines the selected items up with the outer edge or the middle of the selection.
    func align(_ edge: AlignEdge) {
        let frames: [(target: MoveTarget, rect: CGRect)] = selectedFrames()
        guard frames.count > 1 else { return }
        var box: CGRect = frames[0].rect
        for frame in frames { box = box.union(frame.rect) }
        for frame in frames {
            var dx: Double = 0
            var dy: Double = 0
            switch edge {
                case .left    : dx = box.minX - frame.rect.minX
                case .centerX : dx = box.midX - frame.rect.midX
                case .right   : dx = box.maxX - frame.rect.maxX
                case .top     : dy = box.minY - frame.rect.minY
                case .centerY : dy = box.midY - frame.rect.midY
                case .bottom  : dy = box.maxY - frame.rect.maxY
            }
            shift(frame.target, dx: dx, dy: dy)
        }
        commitOffsets()
    }

    /// Equal gaps between three or more items; the first and the last one stay where they are.
    func distribute(horizontally: Bool) {
        var frames: [(target: MoveTarget, rect: CGRect)] = selectedFrames()
        guard frames.count > 2 else { return }
        frames.sort { (a: (target: MoveTarget, rect: CGRect), b: (target: MoveTarget, rect: CGRect)) -> Bool in
            horizontally ? a.rect.midX < b.rect.midX : a.rect.midY < b.rect.midY
        }
        let first: CGRect = frames[0].rect
        let last: CGRect  = frames[frames.count - 1].rect
        var used: Double = 0
        for frame in frames { used += Double(horizontally ? frame.rect.width : frame.rect.height) }
        let span: Double = horizontally ? Double(last.maxX - first.minX) : Double(last.maxY - first.minY)
        let gap: Double  = (span - used) / Double(frames.count - 1)
        var cursor: Double = Double(horizontally ? first.minX : first.minY)
        for frame in frames {
            if horizontally {
                shift(frame.target, dx: cursor - Double(frame.rect.minX), dy: 0)
                cursor += Double(frame.rect.width) + gap
            } else {
                shift(frame.target, dx: 0, dy: cursor - Double(frame.rect.minY))
                cursor += Double(frame.rect.height) + gap
            }
        }
        commitOffsets()
    }

    /// The selected items become one group (an item belongs to one group only).
    func groupSelection() {
        let set: Set<MoveTarget> = selectionSet
        guard set.count > 1 else { return }
        let key: String = template.kind.rawValue
        var list: [[MoveTarget]] = []
        for members in groups {
            let rest: [MoveTarget] = members.filter { (t: MoveTarget) -> Bool in !set.contains(t) }
            if rest.count > 1 { list.append(rest) }
        }
        let sorted: [MoveTarget] = set.sorted { (a: MoveTarget, b: MoveTarget) -> Bool in a.rawValue < b.rawValue }
        list.append(sorted)
        groupsByKind[key] = list
        keepMultiSelection = true
        selectedTarget = sorted.first
        multiSelection = []
        keepMultiSelection = false
        multiSelectMode = false
    }

    /// Dissolves the groups of the selected items.
    func ungroupSelection() {
        let set: Set<MoveTarget> = selectionSet
        let key: String = template.kind.rawValue
        let kept: [[MoveTarget]] = groups.filter { (members: [MoveTarget]) -> Bool in
            Set(members).isDisjoint(with: set)
        }
        groupsByKind[key] = kept
    }

    /// Puts all selected items back to their default position.
    func resetSelectedOffsets() {
        let set: Set<MoveTarget> = selectionSet
        for target in set { resetOffset(for: target) }
    }
}
