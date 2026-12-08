# ScorePost (eu.hansolo.ScorePost)

Score image maker for iPhone and iPad, built for team photographers (basketball first, any league or sport by name).
Creates halftime, final score and Game Day images from a background photo, an overlay (mask), team logos and
score/text. Teams, photos and settings are kept separately per league. Results are only saved to the photo library (add-only).
Successor of the private HoopFrame app. Swift 5 language mode, SwiftUI, SwiftData, iOS 18+.

## Open it in Xcode

1. Create or open the iOS App project `ScorePost` (bundle ID `eu.hansolo.ScorePost`, SwiftUI, SwiftData).
2. Add the `ScorePost/` folder to the target. Delete the Xcode template files `ContentView.swift` and `Item.swift`
   (unused; the root view is `Views/RootView.swift`). Make sure there is only one `@main` (`ScorePostApp.swift`);
   delete any leftover `ScoreShotApp.swift`.
3. Target Info: add `NSPhotoLibraryAddUsageDescription` (Privacy - Photo Library Additions Usage Description),
   otherwise saving crashes.
4. Resources: the fonts in `Resources/Fonts/` and `Resources/FontLicenses.txt` must belong to the target
   (Copy Bundle Resources). Fonts are picked up automatically at runtime, no `UIAppFonts` entries needed.
5. Capabilities: App Group `group.eu.hansolo.ScorePost` (see `ScorePost.entitlements`), set your signing team.

## Features

**Posts and photo**
- **Post types:** Halftime score, Final score, Game Day. Each has its own photo, scores, overlay, layout and text style.
- **Formats:** 4:5, 3:4, 1:1, 1.91:1, 9:16 (1080 px wide export, PNG or JPEG).
- **Photo:** pinch to zoom, drag to pan, double tap to reset. Halftime/final photos survive app termination;
  Game Day photos are stored per home team.
- **Overlay:** built-in gradient mask or your own transparent PNG (format, orientation and box are auto-detected).
- **Teams:** logo import (trim and fit to square PNG), SwiftData teams per league, last selected home/away team is remembered per league.

**Layout (Halftime/Final)**
- **Arrangements:** Horizontal Bottom, Horizontal Top, Vertical Left, Vertical Right.
  Vertical order: home logo, home score, opponent score, opponent logo.
- **Logos above scores:** in the horizontal arrangements each team logo can stand above its score (two columns); the
  Line switch becomes a "vs" between the scores; the band is taller (`stackedSlots` in `SampleTemplates`).
  Saved per post type and league (`KindLook.logosAbove`).
- **Switches:** Logos, Title, Line (separator between the scores); logo size presets small, medium, large.
- **Score box:** Text tool, Box switch. Each score gets a sharp-cornered colored box (default yellow) behind the digits, both
  boxes the same size; the digit color is chosen separately (switching the box on sets black if none was chosen). The box
  replaces the soft plates and the outline of the scores; the digits are drawn smaller to leave room (`ScoreBoxMetrics`).
  Saved per post type and league (`TextStyleSettings.scoreFillHex/scoreBox/scoreBoxHex`).

**Game Day**
- Logos side by side or stacked with "vs", title, date (dd.MM.yyyy) and time on a second row, address
  (shown and movable only when it has text). Switches for Date & time and Address.

**Text**
- **Title text:** editable per post type (default HALFTIME, FINAL, GAME DAY), saved per league, reset button.
- **Text tool:** per post type fill color, outline, title size, score size (both scores always share one size), title font
  and independent score font, all saved per post type and league.
- **Title size:** 30 to 250 %, scales only the title, independent of logo size and scores. Its frame grows with it (from
  the edge next to the scores) and may be wider than the page margins.
- **Font menus:** the chosen font is shown on one line, long names are shortened in the middle.
- **Fonts:** five bundled open fonts plus user-imported fonts.

**Moving things (Layout tool)**
- Game Day: title, date & time, address, the logo group. Halftime/final: title, each team logo, each score, the line or
  "vs". Sponsor logo on every post type. Positions are kept per post type, format and arrangement.
- Orange dashed frames mark movable items; double tap resets, "Reset positions" restores the defaults.
- Snapping with haptic ticks: to the center of the canvas (cyan lines), and to other items (pink lines): center to center,
  and edge to edge between logos, e.g. a logo centered over its score.

**Sponsor logo**
- Optional extra layer for sponsored games. Sponsor logos (PNG with transparency) are imported in the Library (trimmed,
  aspect ratio kept) and shared by all leagues. Per post type and league you choose the sponsor, its size (8 to 50 % of
  the width) and, by dragging, its position. It is drawn on top of everything.

**Library**
- Teams, Sponsors, Overlays, Built-in fonts and My fonts; each section collapses with a tap on its header, the state is remembered.

## Leagues

Everything the editor remembers is stored **per league** (NBA, WNBA, a college league, volleyball ... free-form names).
A league has its own teams, halftime/final/Game Day photos, scores, titles, looks, fonts and positions.
Overlays and imported fonts are shared by all leagues.
- `Models/League.swift`: SwiftData model (name, optional icon, sort order). `Team.leagueID` assigns a team to a league.
- `Services/LeagueScope.swift`: `LeagueScope` turns a storage key or folder into the one of the active league;
  `LeagueBootstrap` runs at app start (creates the first league "Basketball", hands the old data and all teams to it).
- `EditorProject.switchLeague(to:teams:)` reloads everything for another league.
- `Views/LeagueViews.swift`: league switcher (menu in the navigation bar of the Create and Library tabs), sheet to create,
  rename, set an icon and delete a league, `LeagueIcon` (image or monogram of the initials).
- Team picker, Library and team restore only show the teams of the active league; a team can be moved to another league
  in its detail view. Deleting a league removes its teams, photos and settings.

## Persistence

Keys carry the league id as suffix (`ScorePost.scores.<league id>`), session photos live in `SessionPhotos/<league id>/`.

| What | Where |
|---|---|
| Scores, looks (overlay, arrangement, title text, text style with title/score fonts, switches, logo size) | UserDefaults (`ScorePost.scores`, `ScorePost.looks`) |
| Text/logo positions | UserDefaults (`ScorePost.textOffsets`, Game Day per home team in `ScorePost.gameDaySetups`) |
| Last teams, active league | UserDefaults (`ScorePost.homeTeamID`, `ScorePost.awayTeamID`, `ScorePost.activeLeagueID`) |
| Teams, leagues, overlays, sponsors | SwiftData (`Team`, `League`, `MaskItem`, `Sponsor`); sponsor choice and size in `ScorePost.looks` |
| Photos, logos, masks, fonts | Application Support (`GameDayPhotos`, `SessionPhotos`, `Logos`, `Masks`, `Fonts`) |

## Structure

| Area | Files | Purpose |
|---|---|---|
| Models | `Template`, `SampleTemplates`, `CanvasFormat`, `PhotoTransform`, `EditorProject`, `Mask`, `TextLayoutStore`, `Team`, `League`, `Sponsor` | Templates with normalized slots (layout engine in `SampleTemplates`), editor state, looks, positions, SwiftData models |
| Rendering | `CanvasView`, `OutlinedText`, `ScoreFontFitter`, `MaskProvider`, `ExportRenderer` | One view renders preview and export (layers: photo, mask, slots) |
| Services | `LogoProcessor`, `LogoStore`, `MaskProcessor`, `MaskStore`, `FontManager`, `PhotoSaver`, `ScoreStore`, `LeagueScope`, `SessionPhotoStore`, `GameDayPhotoStore`, `TemplateStore` | Image processing, persistence, font registration, add-only save to Photos |
| Views | `RootView`, `EditorView`, `PreviewArea`, `ControlsPanel`, `LibraryView`, `MaskViews`, `TeamViews`, `LeagueViews`, `SponsorViews` | Editor with tool bar (Photo, Match, Layout, Text, Output), library for logos, overlays and fonts |
| Support | `AppDirectories`, `Color+Hex`, `ImageLoader`, `PostDateFormat` | Helpers; date format is fixed (`dd.MM.yyyy`, `HH:mm`, en_US_POSIX) |

Built-in templates: Halftime, Final, Game Day, each for all five formats. The built-in mask is drawn in code.
Logos are imported by the user; none are bundled.

## Fonts and licenses

All built-in fonts are under the SIL Open Font License 1.1 (Orbitron Bold, Anton, Archivo Black, Big Shoulders Bold,
Tektur Medium). The license text and copyright notices are in `Resources/FontLicenses.txt` and shown in the app under
Library > Built-in fonts > Font licenses. Imported fonts are the user's own responsibility.
Not allowed in the app (checked, removed): Slope Opera (non-commercial only), Primal (commercial, Tugcu Design Co.),
DINbek Black (derived from FF DIN, commercial).

## License

ScorePost is released under the Apache License 2.0 (see `LICENSE` in the repository). The bundled fonts keep their own
license, the SIL Open Font License 1.1 (see Fonts and licenses). Team logos, sponsor logos and overlays are not part of
the app and stay with their owners.
