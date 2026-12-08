# ScorePost (eu.hansolo.ScorePost)

Basketball image maker for iPhone and iPad. Creates halftime, final score and Game Day images from a background photo,
an overlay (mask), team logos and score/text. Results are only saved to the photo library (add-only).
Successor of the private HoopFrame app. Swift 5 language mode, SwiftUI, SwiftData, iOS 18+.

## Open it in Xcode

1. Create or open the iOS App project `ScorePost` (bundle ID `eu.hansolo.ScorePost`, SwiftUI, SwiftData).
2. Add the `ScorePost/` folder to the target. Delete the Xcode template files `ContentView.swift` and `Item.swift`
   (unused; the root view is `Views/RootView.swift`). Make sure there is only one `@main` (`ScorePostApp.swift`);
   delete any leftover `ScoreShotApp.swift`.
3. Target Info: add `NSPhotoLibraryAddUsageDescription` (Privacy - Photo Library Additions Usage Description),
   otherwise saving crashes.
4. Resources: the fonts in `Resources/Fonts/` must belong to the target (Copy Bundle Resources). They are picked up
   automatically at runtime, no `UIAppFonts` entries needed.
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
- **Layout switches:** Logos, Title, Line (separator between scores, Halftime/Final); on Game Day also Date & time and
  Address. Logo size presets: small, medium, large.
- **Text tool:** per post type fill color, outline, text size, score size (both scores always share one size), font.
- **Move texts (Layout tool):** Game Day title, date & time, address and the logo group can be dragged. Orange dashed
  frames mark movable items, snap to center with cyan guides and haptic feedback, double tap resets,
  "Reset positions" restores the defaults.
- **Fonts:** four bundled fonts plus user-imported fonts.
- **Teams:** logo import (trim and fit to square PNG), SwiftData teams, last selected home/away team is remembered.

## Persistence

| What | Where |
|---|---|
| Scores, looks (overlay, arrangement, text style, switches, logo size) | UserDefaults (`ScorePost.scores`, `ScorePost.looks`) |
| Text/logo positions | UserDefaults (`ScorePost.textOffsets`, Game Day per home team in `ScorePost.gameDaySetups`) |
| Last teams | UserDefaults (`ScorePost.homeTeamID`, `ScorePost.awayTeamID`) |
| Teams, overlays | SwiftData (`Team`, `MaskItem`) |
| Photos, logos, masks, fonts | Application Support (`GameDayPhotos`, `SessionPhotos`, `Logos`, `Masks`, `Fonts`) |

## Structure

| Area | Files | Purpose |
|---|---|---|
| Models | `Template`, `SampleTemplates`, `CanvasFormat`, `PhotoTransform`, `EditorProject`, `Mask`, `TextLayoutStore`, `Team` | Templates with normalized slots (layout engine in `SampleTemplates`), editor state, looks, positions, SwiftData models |
| Rendering | `CanvasView`, `OutlinedText`, `ScoreFontFitter`, `MaskProvider`, `ExportRenderer` | One view renders preview and export (layers: photo, mask, slots) |
| Services | `LogoProcessor`, `LogoStore`, `MaskProcessor`, `MaskStore`, `FontManager`, `PhotoSaver`, `ScoreStore`, `SessionPhotoStore`, `GameDayPhotoStore`, `TemplateStore` | Image processing, persistence, font registration, add-only save to Photos |
| Views | `RootView`, `EditorView`, `PreviewArea`, `ControlsPanel`, `LibraryView`, `MaskViews`, `TeamViews` | Editor with tool bar (Photo, Match, Layout, Text, Output), library for logos, overlays and fonts |
| Support | `AppDirectories`, `Color+Hex`, `ImageLoader`, `PostDateFormat` | Helpers; date format is fixed (`dd.MM.yyyy`, `HH:mm`, en_US_POSIX) |

Built-in templates: Halftime, Final, Game Day, each for all five formats. The built-in mask is drawn in code.
Logos are imported by the user; none are bundled.

## Fonts and licenses

`Orbitron-Bold` is under the SIL Open Font License. The license of `SlopeOpera`, `Primal` and `DINbek-Black` is not
confirmed. Check or remove them before an App Store release (bundling requires a license that allows embedding).

## Not built yet

- Editable title text per post type (e.g. a different wording than "FINAL SCORE")
- Restore tab, format and font across launches
- Leagues/seasons, template import/export, iCloud sync, undo
- German localization, dark/tinted app icon variants, unit tests for `PhotoTransform`

