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

- **Post types:** Halftime score, Final score, Game Day. Each has its own photo, scores, overlay, layout and text style.
- **Formats:** 4:5, 3:4, 1:1, 1.91:1, 9:16 (1080 px wide export).
- **Photo:** pinch to zoom, drag to pan, double tap to reset. Halftime/final photos survive app termination;
  Game Day photos are stored per home team.
- **Overlay:** built-in gradient mask or your own transparent PNG (format, orientation and box are auto-detected).
- **Arrangements (Halftime/Final):** Horizontal Bottom, Horizontal Top, Vertical Left, Vertical Right.
  Vertical order: home logo, home score, opponent score, opponent logo.
- **Game Day:** logos side by side or stacked with "vs", title, date (dd.MM.yyyy) and time on a second row, address.
- **Title text:** editable per post type (default HALFTIME, FINAL, GAME DAY), saved per league, reset button.
- **Layout switches:** Logos, Title, Line (separator between scores, Halftime/Final); on Game Day also Date & time and
  Address. Logo size presets: small, medium, large.
- **Text tool:** per post type fill color, outline, text size, score size (both scores always share one size), title font and independent score font (saved per post type and league).
- **Sponsor logo:** optional extra layer for sponsored games. Sponsor logos (PNG with transparency) are imported in the
  Library (trimmed, aspect ratio kept) and shared by all leagues. Per post type and league you choose the sponsor,
  its size (8 to 50 % of the width) and, by dragging, its position. It is drawn on top of everything.
- **Move texts (Layout tool):** Game Day title, date & time, address, the logo group and the sponsor logo can be dragged. Orange dashed
  frames mark movable items, snap to center with cyan guides and haptic feedback, double tap resets,
  "Reset positions" restores the defaults.
- **Fonts:** five bundled open fonts plus user-imported fonts.
- **Teams:** logo import (trim and fit to square PNG), SwiftData teams per league, last selected home/away team is remembered per league.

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

## Not built yet

- Restore the selected tab and format across launches
- Reorder leagues (they are sorted by creation order)
- Set results for volleyball (several set scores per post), sport-specific templates
- Seasons, template import/export, iCloud sync (models are CloudKit-compatible), undo
- German localization, dark/tinted app icon variants, unit tests for `PhotoTransform`
- App Store material: German texts, screenshots, privacy policy URL

## Status

Written without access to Xcode, never compiled by the author of the code. Expect a few compiler fixes after changes.
Confirmed on a device: the league layer (migration of existing data, switching, logo import per league, deleting a league).
Still to check on a device: photo gestures, export size (1080 px wide), the new fonts in the export (especially Tektur at
small sizes), separate title and score fonts, Large logo size, 1.91:1 and stacked Game Day layouts, dragging the address
on Game Day, title text per post type and league, the sponsor logo (import, size, position, 9:16 safe zone).
