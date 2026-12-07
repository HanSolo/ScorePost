# ScorePost (eu.hansolo.ScorePost)

Foundation for the new app. Swift 5 language mode, SwiftUI, SwiftData, iOS 18+ (iPhone + iPad).

## Open it in Xcode

Option A (XcodeGen, recommended): `brew install xcodegen && xcodegen generate && open ScorePost.xcodeproj`
Then set your signing team under Signing & Capabilities.

Option B: create an empty iOS App project named ScorePost (bundle ID eu.hansolo.ScorePost, SwiftUI, SwiftData off),
delete its generated Swift files, drag the `ScorePost/` folder in, and add this key to the target's Info:
`NSPhotoLibraryAddUsageDescription` (Privacy - Photo Library Additions Usage Description).

## What is in it

| Area | Files | Purpose |
|---|---|---|
| Models | `Template`, `SampleTemplates`, `CanvasFormat`, `PhotoTransform`, `EditorProject`, `Team` | Data model: templates with normalized slots per format, photo zoom/pan state, current project, SwiftData teams |
| Rendering | `CanvasView`, `OutlinedText`, `MaskProvider`, `ExportRenderer` | One view renders preview AND export (layers: photo, mask, logos/scores/texts) |
| Services | `LogoProcessor`, `LogoStore`, `FontManager`, `PhotoSaver`, `TemplateStore` | Logo trim+fit to square PNG (max 512 px), font import/registration, add-only save to Photos |
| Views | `EditorView`, `PreviewArea`, `ControlsPanel`, `LibraryView`, `TeamViews` | Editor with pinch/drag/double-tap, team picker, library for logos and fonts |

Built-in templates: Halftime, Final, Game Day, each for 4:5, 3:4, 1:1, 1.91:1 and 9:16. Masks are drawn in code
(no artwork shipped). Logos are imported by the user; none are bundled.

## Not built yet (next steps)

1. Custom masks: import a transparent PNG, pick a format, place logo/score slots in a slot editor, store as JSON template.
2. Template package import/export (`.scorepost` zip with template.json + mask PNGs).
3. Leagues/seasons to group teams. 4. Slot styling UI (color, outline, size). 5. iCloud sync (models are CloudKit-compatible).
6. Localization (de/en), app icon, undo, recent projects, unit tests for `PhotoTransform`.

## Status

This was written without access to Xcode, so it has never been compiled. Expect a few compiler fixes on first build.
Only the pan/zoom math (`PhotoTransform`, anchor-fixed pinch) was verified numerically.
Things to check on a device first: two-finger pinch plus drag feel, export pixel size (should be 1080 px wide),
custom font rendering in the export, PhotosPicker multi-select import.
