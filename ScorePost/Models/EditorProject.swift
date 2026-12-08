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
    var date      : Date            = Date()
    var address   : String          = ""

    /// One photo per kind of post (halftime, final, game day).
    private var photoStates: [TemplateKind: PhotoState] = [:]

    /// Halftime and final have separate scores. They are saved on every change,
    /// so they survive an app restart.
    private var scores: [String: ScorePair] = ScoreStore.load()

    /// Overlay choice and orientation per kind of post, saved across launches.
    private var looks: [String: KindLook] = LookStore.load()

    /// Where the user dragged the title of halftime/final (per post kind and format).
    private var textOffsets: [String: SlotOffset] = TextLayoutStore.load()

    /// Game day layout, logo arrangement and address per home team.
    private var gameDaySetups: [String: GameDaySetup] = GameDaySetupStore.load()

    /// true: dragging in the preview moves the texts; false: it pans the photo.
    var movingTexts = false

    /// Guide lines shown while a dragged item sits exactly in the middle of the canvas.
    struct SnapGuide: Equatable {
        var vertical   = false     // item is centered horizontally
        var horizontal = false     // item is centered vertically
    }
    var snapGuide = SnapGuide()

    /// The league the editor works in. Scores, looks, positions, photos and the chosen teams belong to it.
    private(set) var leagueID: UUID? = LeagueScope.current

    init() {
        loadSessionPhotos()
        applyMaskFormat()
        clampTransform()
    }

    /// Halftime and final photos survive the app being ended in the background.
    private func loadSessionPhotos() {
        for kind in [TemplateKind.halftime, .final] {
            if let stored = SessionPhotoStore.shared.load(kind: kind) {
                photoStates[kind] = PhotoState(image: stored.image, transform: stored.transform)
            }
        }
    }

    /// Switches to another league. Everything that is stored per league is reloaded: scores, looks, positions,
    /// Game Day setups, the halftime/final photos and the last home and away team.
    /// Pass the teams (at least those of the new league); the stored teams are looked up among them.
    func switchLeague(to id: UUID, teams: [Team]) {
        guard id != leagueID else { return }
        LeagueScope.setCurrent(id)
        leagueID      = id

        scores        = ScoreStore.load()
        looks         = LookStore.load()
        textOffsets   = TextLayoutStore.load()
        gameDaySetups = GameDaySetupStore.load()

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
            looks[template.kind.rawValue, default: KindLook()].title = newValue == template.defaultTitle ? nil : newValue
            LookStore.save(looks)
        }
    }

    var hasCustomTitle: Bool { looks[template.kind.rawValue]?.title != nil }

    func resetTitle() { title = template.defaultTitle }

    // MARK: - Overlay and layout

    var maskChoice: MaskChoice {
        get { looks[template.kind.rawValue]?.mask ?? .builtIn }
        set {
            looks[template.kind.rawValue, default: KindLook()].mask = newValue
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
        get { customMask?.orientation ?? looks[template.kind.rawValue]?.orientation ?? .horizontal }
        set {
            looks[template.kind.rawValue, default: KindLook()].orientation = newValue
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
            guard let target = result.slots[i].kind.moveTarget(isGameDay: isGameDay),
                  let r = unionRect(of: target, in: base) else { continue }
            let o = clamped(offset(for: target), rect: r, target: target)
            result.slots[i].rect.x += o.dx
            result.slots[i].rect.y += o.dy
        }

        // Text color and size of this kind of post
        let ts = textSettings
        for i in result.slots.indices where !result.slots[i].kind.isLogo {
            let kind = result.slots[i].kind
            var style = result.slots[i].style
            style.fillHex = ts.fillHex
            if kind != .separator {
                if !ts.outline { style.strokeHex = nil } else if style.strokeHex != nil { style.strokeHex = ts.strokeHex }
                style.fontScale *= kind.isScore ? ts.scoreScale : ts.textScale
            }
            result.slots[i].style = style
        }
        return result
    }

    /// Color and size of the texts, saved per kind of post.
    var textSettings: TextStyleSettings {
        get { looks[template.kind.rawValue]?.text ?? TextStyleSettings() }
        set {
            looks[template.kind.rawValue, default: KindLook()].text = newValue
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

        let options = LayoutOptions(separator: showSeparator, logos: showLogos ? logoSize : nil, showTitle: showTitle,
                                    showDateTime: showDateTime,
                                    showAddress: showAddress && !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        if template.kind == .gameDay {
            result.slots = SampleTemplates.gameDaySlots(format, vertical: logosVertical, options: options)
        } else {
            result.slots = SampleTemplates.scoreSlots(format, orientation: orientation, box: customMask?.box, options: options)
        }
        return result
    }

    /// Team logos can be switched off (e.g. when the overlay already contains them).
    var showLogos: Bool {
        get { looks[template.kind.rawValue]?.showLogos ?? true }
        set {
            looks[template.kind.rawValue, default: KindLook()].showLogos = newValue
            LookStore.save(looks)
        }
    }

    /// Small, medium or large team logos.
    var logoSize: LogoSize {
        get { looks[template.kind.rawValue]?.logoSize ?? .medium }
        set {
            looks[template.kind.rawValue, default: KindLook()].logoSize = newValue
            LookStore.save(looks)
        }
    }

    /// Title text ("FINAL", "GAME DAY" ...), can be switched off when the overlay already contains it.
    var showTitle: Bool {
        get {
            // Default as before: shown on the built-in horizontal layout and on game day, hidden with an
            // imported overlay or the vertical layout (the user can switch it on there).
            looks[template.kind.rawValue]?.showTitle
                ?? (template.kind == .gameDay || (customMask == nil && orientation.isHorizontal))
        }
        set {
            looks[template.kind.rawValue, default: KindLook()].showTitle = newValue
            LookStore.save(looks)
        }
    }


    /// Game day: date and time rows.
    var showDateTime: Bool {
        get { looks[template.kind.rawValue]?.showDateTime ?? true }
        set {
            looks[template.kind.rawValue, default: KindLook()].showDateTime = newValue
            LookStore.save(looks)
        }
    }

    /// Game day: address line.
    var showAddress: Bool {
        get { looks[template.kind.rawValue]?.showAddress ?? true }
        set {
            looks[template.kind.rawValue, default: KindLook()].showAddress = newValue
            LookStore.save(looks)
        }
    }

    /// Thin line between the two scores (default: on for final, off for halftime).
    var showSeparator: Bool {
        get { looks[template.kind.rawValue]?.separator ?? (template.kind == .final) }
        set {
            looks[template.kind.rawValue, default: KindLook()].separator = newValue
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
        var id     : MoveTarget { target }
    }

    private func offsetKey(_ target: MoveTarget) -> String {
        // The stacked logo group has a different shape, so it keeps its own position
        let name = target == .logoGroup && logosVertical ? "logoGroupV" : target.rawValue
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
        for slot in slots where slot.kind.moveTarget(isGameDay: isGameDay) == target {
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
            return MoveItem(target: target, rect: NormalizedRect(x: r.minX, y: r.minY, width: r.width, height: r.height))
        }
    }

    /// Dragging moves items only if the user switched to that mode and there is something to move.
    var textEditing: Bool { movingTexts && !movableItems.isEmpty }

    /// A text keeps its center on the canvas, the logo group stays fully on it. Not-a-number becomes 0.
    private func clamped(_ offset: SlotOffset, rect r: CGRect, target: MoveTarget) -> SlotOffset {
        var o = offset
        if !o.dx.isFinite { o.dx = 0 }
        if !o.dy.isFinite { o.dy = 0 }
        if target == .logoGroup {
            o.dx = min(max(o.dx, -r.minX), 1 - r.maxX)
            o.dy = min(max(o.dy, -r.minY), 1 - r.maxY)
        } else {
            o.dx = min(max(o.dx, 0.05 - r.midX), 0.95 - r.midX)
            o.dy = min(max(o.dy, 0.03 - r.midY), 0.97 - r.midY)
        }
        return o
    }

    /// Moves a text (its center stays on the canvas) or the logo group (it stays fully on the canvas).
    func setOffset(_ offset: SlotOffset, for target: MoveTarget) {
        guard let slots = baseVariant?.slots, let r = unionRect(of: target, in: slots) else { return }
        var o = clamped(offset, rect: r, target: target)

        // Snap to the middle of the canvas when close (2.5 % of its width/height)
        let threshold = 0.025
        var guide = SnapGuide()
        if abs(r.midX + o.dx - 0.5) < threshold { o.dx = 0.5 - r.midX; guide.vertical   = true }
        if abs(r.midY + o.dy - 0.5) < threshold { o.dy = 0.5 - r.midY; guide.horizontal = true }
        if (guide.vertical && !snapGuide.vertical) || (guide.horizontal && !snapGuide.horizontal) {
            UISelectionFeedbackGenerator().selectionChanged()
        }
        if guide != snapGuide { snapGuide = guide }

        if template.kind == .gameDay {
            gameDaySetups[setupKey, default: GameDaySetup()].offsets[offsetKey(target)] = o
        } else {
            textOffsets["\(template.kind.rawValue)|\(offsetKey(target))"] = o
        }
    }

    /// Call when a drag starts: shows the guides if the item is already centered, without a haptic tick.
    func beginMove(_ target: MoveTarget) {
        guard let slots = baseVariant?.slots, let r = unionRect(of: target, in: slots) else { return }
        let o = offset(for: target)
        snapGuide = SnapGuide(vertical: abs(r.midX + o.dx - 0.5) < 0.001, horizontal: abs(r.midY + o.dy - 0.5) < 0.001)
    }

    /// Call when a drag ends.
    func endMove() { snapGuide = SnapGuide() }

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
        maskChoice = choice
        applyMaskFormat()
        clampTransform()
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

    /// Photo of the currently selected template kind.
    var photo: UIImage? { photoStates[template.kind]?.image }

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

    /// Sets (or removes, with nil) the photo of the current template kind.
    func setPhoto(_ image: UIImage?) {
        let kind = template.kind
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
        UserDefaults.standard.set(team?.id.uuidString, forKey: Self.homeTeamKey)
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
        UserDefaults.standard.set(team?.id.uuidString, forKey: Self.awayTeamKey)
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
