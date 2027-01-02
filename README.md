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
- **Safe zone:** the toggle in the layout panel dims everything outside the 3:4 window of Instagram's profile grid (and on
  9:16 the top and bottom 240 px that the Story and Reel interface covers) and draws red dashed lines along its edges, so it
  stays visible on dark photos. While it is shown, items snap with their edges to the inside of the zone (blue line);
  items that do not fit into the zone on an axis are left alone (`CanvasFormat.safeWindow`, `EditorProject.safeZoneOn`).
- **Formats:** 4:5, 3:4, 1:1, 1.91:1, 16:9 (1200 x 675, for X), 9:16 (1080 px wide export, 1200 px for 16:9, PNG or JPEG).
- **Photos from Files and camera folders:** "From Files or camera folder..." in the Photo tool opens a browser
  (`PhotoBrowserSheet`). The chosen folder is remembered with a bookmark (`FolderAccess`); photos come as a grid, newest
  first, with capture time, RAW badge and the in-camera star rating, filter "All / Only rated / 2-5 stars and more" (remembered), thumbnail size slider (remembered; above about 170 pt the thumbnails are decoded at 1000 px instead of 500), 3:2 cells showing the whole photo; a note appears when no file in the folder has a rating, optional hiding of the JPEG
  next to a RAW. A single file can be picked too. RAW (ARW, CR2/CR3, NEF, RAF, RW2, DNG ...) is decoded by Core Image
  (`CIRAWFilter`, scaled while decoding); which camera models work depends on the iOS version. Stars are read from
  `xmp:Rating` in the first 192 KB of the file (Nikon Z9 NEF verified); Sony keeps it in the MakerNote (tag 0x2002, `sonyRating`, checked with an ILCE-7 ARW
  whose rating a tool had set; not yet with an in-camera rating); Canon EOS R5 CR3 has `xmp:Rating` at about 33 KB (works with the XMP reader); Fuji X-H2S RAF verified (2026-12-28): `xmp:Rating` sits at about 65 KB inside the embedded JPEG, works with the XMP reader, no change needed, confirmed on a device; Panasonic and Leica still to check with sample files. Code: `Services/PhotoFiles.swift`, `Views/PhotoBrowserSheet.swift`.
- The Save button in the tool bar is a filled capsule (accent color, white text; on the iPhone only the symbol), so it cannot be mistaken for the selected tab.
- **Photo:** pinch to zoom, drag to pan in every direction (a photo edge can reach the middle of the canvas, so a small window in an overlay can show any part of the photo; borders that appear are filled with a blurred copy and are up to you), double tap to reset. Halftime/final photos survive app termination;
  Game Day photos are stored per home team.
- **Darkness:** Layout tool, slider for the built-in overlay (0 to 100 %): how strongly its dark gradient dims the photo. Default 100 % for halftime/final, 40 % for Game Day. Saved per post type and league (`KindLook.dim`).
- **Overlay:** built-in gradient mask or your own transparent PNG (format, orientation and box are auto-detected); import from Files or from Photos (the raw file data is read, so PNG transparency is kept; JPEG/HEIC copies without transparency are rejected with a message). Sponsor logos can be imported from Files or Photos too.
- **Teams:** logo import (trim and fit to square PNG), SwiftData teams per league, last selected home/away team is remembered per league.

**Layout (Halftime/Final)**
- **Arrangements:** Horizontal Bottom, Horizontal Top, Vertical Left, Vertical Right.
  Vertical order: home logo, home score, opponent score, opponent logo.
- **Logos above scores:** in the horizontal arrangements each team logo can stand above its score (two columns); the
  Line switch becomes a "vs" between the scores; the band is taller (`stackedSlots` in `SampleTemplates`).
  Saved per post type and league (`KindLook.logosAbove`).
- **Switches:** Logos, Title, Line (separator between the scores); logo size presets small, medium, large.
- **Score box:** Text tool, Scores page, box switch. Each score gets a sharp-cornered colored box (default yellow) behind the digits, both
  boxes the same size; the digit color is chosen separately (switching the box on sets black if none was chosen). The box
  replaces the soft plates and the outline of the scores; the digits are drawn smaller to leave room (`ScoreBoxMetrics`).
  Saved per post type and league (`TextStyleSettings.scoreFillHex/scoreBox/scoreBoxHex`).
  Each score can be drawn as an outline without fill (real glyph paths, `HollowText`) and has its own digit and box color;
  the outline is not combined with the box. The Texts page can draw title, date, time, address and "vs" as an outline too.

**Game Day**
- Logos side by side or stacked with "vs", title, date (dd.MM.yyyy) and time on a second row, address
  (shown and movable only when it has text). Separate switches for Date, Time and Address (the time moves up when the date is off).
- Date and time are remembered per league (`GameDayDateStore`). A long address that would shrink below 70 % of its size is
  shown on two centered rows (`AddressWrap`, split after a comma if possible).

**Text**
- **Title text:** editable per post type (default HALFTIME, FINAL, GAME DAY), saved per league, reset button.
- **Text tool:** two pages (Game Day has only the first). *Texts*: Style Filled or Outlined (outlined = transparent fill, the
  color becomes the line color), Color, Border (dark border around filled letters), title size, title font. *Scores*: score size,
  score font, colored box switch, one row per score (Home/Away: Filled or Outlined, digit color, box color), Border for filled
  digits. A reset button next to the page switch restores all text settings. All saved per post type and league.
- **Game Day logo placement:** Grouped (side by side or stacked, moved as a group) or Free (each logo and the "vs" on its
  own, with grid, snap and guides; "vs" hidden by default). Switching to Free keeps the current positions
  (`GameDaySetup.logosFree`, `freeVersus`).
- **Game Day sizes:** title, date & time, "vs" and address each have their own size slider (30 to 250 %); on
  halftime/final with logos above the scores the "vs" has one too (`dateScale`, `vsScale`, `addressScale`).
- **Title size:** 30 to 250 %, scales only the title, independent of logo size and scores. Its frame grows with it (from
  the edge next to the scores) and may be wider than the page margins.
- **Font menus:** the chosen font is shown on one line, long names are shortened in the middle.
- **Fonts:** five bundled open fonts plus user-imported fonts.
- **Player of the match (4th post type "Player"):** title, first and last name, jersey number and up to six statistics
  (value above, label below, centered; all blocks share one size). Labels (PTS, REB, AST, EFF, STL, BLK) are editable
  and saved per league (`PlayerInfo`, `PlayerStore`). Arrangement, overlay, photo, sponsors, fonts, colors, outline and
  positions work as for halftime/final; the big number is drawn behind the names with its own visibility slider.
  Title, first name, last name, number, stat values and stat labels each have their own font, size and filled/outlined
  setting (`PartStyle` in `TextStyleSettings.parts`); first and last name have separate sizes and can be moved separately.
- **Brightness and contrast:** two sliders in the Photo tab (also in Quick mode, saved per kind of post). Brightness +1 adds a second copy of the photo (one stop), negative values add a black layer; contrast uses `.contrast`.
- **iPhone Save button:** moved from the top right to the right end of the bottom tool bar.
- **iPad toolbar:** the Quick/Design switch sits at the right, beside the Create/Library tab bar (iPhone: centered).

**Moving things (Layout tool)**
- Game Day: title, date & time, address, the logo group. Halftime/final: title, each team logo, each score, the line or
  "vs". Sponsor logo on every post type. Positions are kept per post type, format and arrangement.
- Orange dashed frames mark movable items. Moving needs a selection: tap an item (smallest frame under the finger, or the
  nearest within about 20 points; tapping the same spot again picks the next item there), or tap its name chip under the
  preview. The selected item has a solid frame with a name label (tap its x to deselect; a tap on nothing deselects too)
  and moves when you drag anywhere on the preview, so the finger never covers it. Four arrows move it by one grid cell
  (half a percent without grid). Double tap resets the selected item (all items when none is selected), "Reset positions"
  restores all defaults (`SelectionBar`, `EditorProject.selectedTarget`).
- **Grid:** Layout tool, "Snap to grid" with cell sizes 2.5, 5 or 10 % of the canvas width (square cells, one setting for the whole app).
  The grid is shown faintly while editing and clearer while dragging. Logos snap with an edge or their center, texts and
  scores with their center. Order of priority: canvas center, other items, grid.
- Snapping with haptic ticks: to the center of the canvas (cyan lines), and to other items (pink lines): center to center,
  and edge to edge between logos, e.g. a logo centered over its score.

**Sponsor logo**
- Optional extra layer for sponsored games. Sponsor logos (PNG with transparency) are imported in the Library (trimmed,
  aspect ratio kept) and shared by all leagues. Per post type and league you choose the sponsor, its size (8 to 50 % of
  the width) and, by dragging, its position. It is drawn on top of everything.
- **Second sponsor (halftime/final only):** "2nd sponsor" with its own size, saved per post type and league
  (`KindLook.sponsor2ID`, `sponsor2Scale`). It starts in the free corner next to the first one (above/below it in the
  vertical arrangements) and can be dragged like the first (`MoveTarget.sponsor2`).

**About**
- Info button in the Library toolbar: app icon, version and build, privacy note, Apache 2.0 notice, link to the font licenses (`AboutView`).

**Export and import (move to another device)**
- Library tab, section "Move to another device". Export: choose leagues (with teams, logos, looks, text styles, positions,
  titles, Game Day setups and date), overlays, sponsor logos and your own fonts; the app writes one `ScorePost.scorepost`
  file that you share (AirDrop, iCloud Drive, Mail). Import: pick the file (or open it with ScorePost) and see what it
  holds; "Keep mine" only adds new items, "Overwrite" replaces items with the same id (teams, overlays, sponsors, fonts and the
  stored layouts of leagues).
- The selected home and away team of each league travel with the package, so the Game Day positions that are stored per
  home team show up right away.
- Teams, overlays, sponsors and leagues keep their ids, so the stored layouts still point at the right items. Files get new
  names on the receiving device. Photos, scores and the grid setting are not included.
- Two devices that were set up separately have different ids for "the same" league, team, overlay or sponsor. On import such
  items are matched by name (teams by name and city within the league). Overlays are the same when name, format and orientation match, sponsors by name; an item that is already there (also twice, on the device or in the package) is never added again. With "Overwrite" the device adopts the imported id
  (the halftime/final photos and Game Day photos follow); with "Keep mine" the item is left alone and nothing is duplicated.
- Format: `SPK1`, 8 byte manifest length, JSON manifest, then the files back to back (`TransferPackage.swift`); the
  logic is in `TransferService.swift`. To open a package straight from Files or AirDrop, the target needs the exported type
  `eu.hansolo.scorepost.package` (extension `scorepost`) and a document type in Info (`onOpenURL` handles the file).

**Quick and Design mode**
- A switch at the top ("Quick" / "Design", remembered) separates the two jobs. Quick shows only Photo and Match (teams with a swap button, scores with big plus and minus buttons, title, "Continue as Final" for halftime posts). Design adds Style and Elements. Settings (safe zone, JPEG export) sit behind the gear in the navigation bar. Quick is the default.
- The panel under the preview has a grip: drag it up or down, or tap it, to switch between small, medium and large (remembered). In the Design tab, tapping a text in the preview selects it for styling and dragging moves it; the sections of the tab fold in and out.

**Game Day design** (tab "Design", only for the Game Day post; saved per home team)
- Four free text lines (header, subtitle under the title, extra line under the address, footer), each with a switch; empty lines are not shown. They move like every other text.
- Team names next to the logos (below or above, side-by-side logos only), separator "VS", "AT", "@" or an own text.
- Date and time: formats (19.12.2026, 12/19/2026, 19/12/2026, 2026-12-19, short forms, "December 19", "19 December", with weekday), 12 or 24 hour clock (English only), or an own text such as "TONIGHT".
- Style per text (title, date, time, address, separator, team names, extra lines): own color, capitals, letter spacing, shadow, size, icon (calendar, clock, pin, ball), thin lines left and right, and a plate behind the text (color, "From logo", border, opacity, slant, rounded ends, full width). The title can show its last word in a second color or as an outline.
- Date and time are two separate items in the Layout tab and can be moved independently (an older shared offset now only moves the date).
- Both team names are drawn at the same size: the size at which the longer name fits.
- Icons: the icon of a text is chosen in a sheet with SF Symbols sorted by sport (basketball, volleyball, ice hockey, soccer, handball, football, rugby, baseball, tennis, racket, field, water and winter sports, general, date/time/place). Symbols that the installed system does not have are left out (`IconCatalog.swift`).
- Own icons (`IconItem`, shared by all leagues): import a PNG with a transparent background from Photos or Files, in the Library ("Icons") or directly in the icon sheet. They take the color of the text, or keep their own colors ("Keep the colors of my icons"). A text refers to an icon by its id, so export/import keeps the link: icons travel with the "Sponsor logos and icons" option; the image file is named after the id.
- The icon can stand before or after the text. The four free lines are called Header, Subtitle, Extra line and Footer in the Layout tab and in the style list.
- A short tour (`IntroView.swift`) is shown once on the first start and can be opened again in Library > About > Help.
- The title of the Player of the Match post has the same box (color, "From logo", border, opacity, slant, rounded ends, full width) in Text > Title (`PlateEditor`, saved in `TextStyleSettings.titleItem`).
- Player post: every part (title, first name, last name, number, stat values, stat labels) can have its own text color (`PartStyle.fillHex`); "Use shared color" returns to the color set for all texts.
- Library: entries (teams, sponsors, icons, overlays, own fonts) can be deleted by swiping, with the Edit button (minus signs) or with the context menu (right click, long press), which asks for confirmation first. This also works for the iPad app on a Mac.
- Teams without a logo: Library > + > "New team without logo..." (name, optional city). The name is drawn where the logo would be, broken into up to three lines of one common size (`TeamNameLogo.swift`), in the title font and color. A logo can be added, changed or removed later in the team's page. In a `.scorepost` package such a team has no logo blob (`logo` is null).
- Sliders: a double tap on a slider row (label, slider or value) puts it back to its default (`ResetOnDoubleTap.swift`), like in Lightroom. Brightness and contrast go to 0, sizes to 100 %, darkness and sponsor size to their usual defaults.
- Text tool, all post types: the same controls for every text (`partSection`): Size, Color (with "Use shared color"), Filled/Outlined, Border (on/off and color) and Font, in collapsible sections. Halftime/final: Title (and "vs" when the logos stand above the scores); Game Day: Title, Date, Time, Address, "vs", Team names, Header, Subtitle, Extra line, Footer, Extra line 2; Player: as before. Above them the shared color, border, style and font ("All texts"). Storage: Game Day in `ItemStyle` (`fontName`, `outlined`, `border`, `strokeHex`, per home team), the others in `PartStyle` (`TextStyleSettings.parts`, keys "title", "versus", ...); `EditorProject.partLook/setPartLook/ownLook(for:)` route between them.
- Game Day: fifth free text line "Extra line 2" (`SlotKind.text5`, `MoveTarget.text5`, `ItemKey.extra(5)`), placed under the extra line.
- Date and time: own patterns (`TextStyleSettings.datePattern`, `timePattern`, Unicode date format such as `dd MMMM yyyy` or `HH:mm 'Uhr'`) and a language for month and weekday names (`dateLanguage`: English, German, Dutch, French, Spanish, Italian); new styles "19 December 2026" and "December 19, 2026".
- Three starter looks (Plates, Clean, Two-tone) set these options in one tap and use the dominant color of the home logo (`LogoColor.swift`). Everything can be changed afterwards; "Back to plain design" removes it all.
- Styled texts are drawn by `StyledText.swift`; texts without any of these options use the old drawing path unchanged. A two-row address ignores the plate and icon options.
- Zoom out: the photo can be made smaller than the canvas (down to 25 percent), for overlays that leave little room. The rest of the canvas is filled with a blurred, darkened copy of the photo. Pinch to zoom out or in, double-tap resets.
- Photo look (Photo tab, every kind of post, saved per kind): black and white, color tint with strength, colored overlay gradient (built-in overlay).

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
| Game Day date and time | UserDefaults (`ScorePost.gameDayDate`, per league) |
| Packages (export/import) | one `.scorepost` file, no stored state |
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
| Views | `RootView`, `EditorView`, `PreviewArea`, `ControlsPanel`, `LibraryView`, `MaskViews`, `TeamViews`, `LeagueViews`, `SponsorViews`, `AboutView` | Editor with tool bar (Photo, Match, Style, Elements) and a gear for settings, library for logos, overlays and fonts |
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

- **Rotated title and subtitle:** in the Text tab, "Title" (all four post types) and "Subtitle" (Game Day) have a Rotation row (0, 90, 180, 270 degrees). The frame turns around its center and, for a quarter turn, becomes as long as the text, so the selection frame and the touch area match; the text is then moved and sized like any other. Stored as `turns` (quarter turns clockwise, optional) in `PartStyle` (halftime, final, player) or `ItemStyle` (Game Day), and as `SlotStyle.turns` in the drawn slot.

- **Separate logo sizes:** under "Logo size" two sliders "Home logo" and "Away logo" (40 to 160 %, double-tap resets) scale each team logo on its own around its center, in halftime, final and Game Day. Stored per post type as `KindLook.homeLogoScale`, `awayLogoScale` (optional); applied in `EditorProject.variant` to the logo slot frames, so the move frames and the plates behind the logos follow.

- **Score glow:** in the Scores tab each score has a "glow" switch with its own color (default orange-red) and a shared "Glow size" slider (30 to 200 %). Drawn as three stacked soft shadows behind the digits in `SlotView.text`, so it works with fill, outline, border and box. Stored as `TextStyleSettings.homeScoreGlowHex`, `awayScoreGlowHex` (nil = off), `scoreGlowSize`, and per slot as `SlotStyle.glowHex`, `glowSize`.
- Glow settings (shared by both scores): "Glow size" (radius), "Spread" (how far the soft outer layers reach, 20 to 200 %) and "Strength" (opacity, 10 to 100 %, default 60 %). Base radius is 7 % of the font size. Stored as `scoreGlowSize`, `scoreGlowSpread`, `scoreGlowOpacity` (optional); the three shadows have radius r, r * (1 + 1.2 * spread), r * (1 + 3 * spread) and opacity s, 0.8 s, 0.55 s.
- **Score gradient:** each score has a "gradient" switch (Scores tab) and a shared "Gradient" slider (10 to 80 %, default 40 %). The digits are filled top to bottom with a lighter color, the fill color and a darker color (the fill mixed with white or black by that amount); the colors sit between the top of the digits and the baseline, measured from the font metrics. Only the fill changes, not the border or the glow; outlined scores have no fill and stay as they are. Stored as `TextStyleSettings.homeScoreGradient`, `awayScoreGradient`, `scoreGradientAmount` and `SlotStyle.gradientAmount`.
- **Score size down to 20 %:** the "Score size" slider now goes from 20 to 100 % (was 50 to 100 %). It is stored per post type, so halftime and final can have different sizes. Both scores always share one size, the smaller one that fits the longer score, so a three-digit score shrinks both.


## UI rebuild (Photo, Match, Style, Elements)

- **Four tabs:** Photo, Match, Style, Elements (Quick mode: Photo and Match). `EditorTool` in `ControlsPanel.swift` is the shell; the tabs are `extension ControlsPanel` in `MatchPanel.swift`, `StylePanel.swift`, `ElementsPanel.swift`. The old Layout, Text, Design and Output tabs are gone; `GameDayStylePanel.swift` now only holds `PlateEditor`.
- **Element inspector:** tap an element in the preview (or choose its chip in the bar under the preview) and the Elements tab shows only that element, always in the same order: text, size, rotation (title and subtitle), color, filled or outlined, border, font, then its effects (`ItemEffectsEditor`: capitals, shadow, lines, spacing, icon, plate) and, for scores, gradient and glow. Nothing selected: settings shared by all texts and the Position section (grid, reset positions). Tapping an item while the Style tab is open jumps to Elements.
- **Style tab:** Looks (starter looks for Game Day, saved looks, copy style to another kind of post, back to plain design), overlay and format, arrangement, logos with separate sizes, team names and separator, sponsors, photo look.
- **Saved looks:** `SavedLook`/`SavedLookStore` (per league). A look keeps `KindLook`, offsets and, for Game Day, the setup; not texts, scores or photos. `copyStyle(to:)` copies text style, overlay darkness and photo look to another kind.
- **Undo and redo:** `EditorProject` records snapshots of looks, text offsets and Game Day setups (changes within 0.6 s count as one step). Buttons in `EditBar` under the preview in Design mode.
- **Hold to compare:** while the button in `EditBar` is touched, `CanvasView` shows only the photo.
- **Shared controls (`Kit.swift`):** `ParamSlider` (reset button, double tap resets), `InfoNote` (info popover instead of caption text), `KitSection` (collapsible, remembered), `KitRow`.
- **Quick actions:** `swapTeams()`, `continueAsFinal()`, big score buttons.
- Written blind like everything else: never compiled. Expect compiler fixes; use Product > Clean Build Folder.

## Several items, typed slider values

- **No tap on the panel grip:** the grip above the panel only resizes the panel by dragging; a tap does nothing (quick taps on the arrow buttons hit it by accident). The double tap on the preview (reset of the photo or of the selected items' positions) and the double tap reset on sliders stay.
- **Typed slider values:** every `ParamSlider` has an editable percent field (number pad, whole percent, kept inside the slider range). A check mark ends the input. Double tap reset works on the label and the slider, not on the field.
- **Select several:** in the bar under the preview the list button switches multi-select mode on; tapping chips or items in the preview then adds or removes them. `EditorProject.multiSelection` plus `selectedTarget`; `selectionSet` adds the groups and keeps only items of the current layout.
- **Move together:** a drag or the arrow buttons move the whole selection (`moveSelection`): the dragged item snaps to guides (the others are ignored as snap targets via `snapIgnore`), the rest follow by the same distance.
- **Align and distribute:** Elements tab. Align left, center, right, top, middle, bottom to the outer box of the selection; distribute horizontally or vertically (three or more items) with equal gaps, first and last stay.
- **Groups:** `groupsByKind` (per kind of post, per league, `ItemGroupStore`). Tapping any member selects the whole group; the Elements tab shows Ungroup. Game Day groups are per kind, not per home team.
- Not compiled; Product > Clean Build Folder.

- **Player names:** first and last name now give the same text size at the same percentage. Both size their text from the height of their frame, and the first name's frame is lower, so its text gets the inverse factor (`SampleTemplates.firstNameRatio`, 0.20 / 0.38). The default is unchanged: without an own value the first name is shown at that ratio (the slider shows about 53 %, reset goes back to it). A stored first-name size from before is now about 1.9 times bigger.
- **Groups snap as a whole:** while several items move together, the center lines, the lines to other items (not the members), the safe zone and the grid use the bounding box of the group (its middle, not the middle of one member). The snapping code is `EditorProject.snapped(_:rect:block:excluding:)`, shared with single items. The group stops at the canvas edge as one piece.
- **Title size is the same everywhere:** the title slider shows the size relative to a halftime post title (`EditorProject.titleSizeUnit`: drawn height of the title frame times its font factor, divided by 5 % of the canvas height times 0.85). Stored `textScale` is unchanged (shown value = `textScale * unit`), so no saved look changes; only the number on the slider and the reset value differ per kind of post and layout (a Game Day title starts at about 230 %). Range 30 to 400 %.
- **Big jersey number (player post):** the number size goes from 30 to 300 %. Above 100 % its frame grows around the center (both sides by the factor), so the number can be larger than its area and cover the photo (the canvas clips it); combined with the "Visibility" slider it works as a ghost number. Below 100 % the text shrinks inside the frame as before.
- **Typing a slider value (fix):** the percent field works on a text draft. While typing, the slider follows as soon as the number is inside its range and the text is never rewritten; leaving the field (check mark) clamps the value into the range. Before, each keystroke was clamped and written back, so "150" turned into "30" and then "305".
- **Player names, real fix:** a text is shrunk to fit the height of its frame (`minimumScaleFactor` with a fixed frame), so the lower first-name frame capped the first name and the font factor of the earlier fix did nothing above about 50 %. Both name frames now have the same height (the first name frame is centered where the lower one was, so frames overlap a bit); the first name is still shown at `firstNameRatio` by default. Above 100 % the frame height grows with the factor (both names), so percentages above 100 % keep working.

- **Noise reduction (high ISO):** slider "Noise reduction" under Brightness and Contrast (Photo tab, also in Quick mode), saved per kind of post like the other look values (`KindLook.photoDenoise`, 0...1). `PhotoDenoise.apply` (Core Image): (1) color noise: gaussian blur of the photo, combined with the original through `luminosityBlendMode` (colors from the blurred copy, brightness from the original); (2) brightness noise: `CIFilter.noiseReduction`. It works on the photo after import (3200 px), not on the RAW data, so it is milder than the RAW-stage noise reduction of a RAW converter. The result is calculated in the background after a short pause (`EditorProject.refreshDenoise`, triggered by `denoiseToken`) and kept per kind of post; the stored photo is never changed. `ensureDenoised()` runs before every export, so the saved image always has the chosen value. Not compiled; Product > Clean Build Folder.

- **Photo moving stays as before:** the photo is moved and zoomed in the Photo and Match tabs; in the Style and Elements tabs a drag moves items (a first change that moved the photo in every tab was taken back).
- **Photo snaps to the middle:** while dragging, the middle of the photo snaps to the middle of the canvas within 10 screen points (cyan guide lines like for items, with a haptic tick). While pinching, the zoom snaps to 100 % (start size) within 3 %. The cyan center guides are now drawn independent of the item mode (`PreviewArea`).
- **Move hint:** after a photo was loaded (`EditorProject.photoLoadCount`), a four-arrow symbol with "Drag to move, pinch to zoom" shows for about 2.4 s; it fades out at the first touch and appears only for the first 4 loaded photos (`@AppStorage("ScorePost.moveHintCount")`). Not compiled; Product > Clean Build Folder.

- **High-ISO hint:** when a photo is loaded (photo picker or Files/RAW browser), its ISO is read from the EXIF data (`PhotoFiles.iso(url:)`, `PhotoFiles.iso(data:)`: `ISOSpeedRatings`, otherwise `ISOSpeed`) and kept per kind of post in memory (`EditorProject.photoISO`, not saved across launches). From ISO 6400 on and while noise reduction is 0, the Photo tab shows a hint under Contrast with an Apply button (sets noise reduction to 40 %). The files without an ISO value show nothing. Not compiled; Product > Clean Build Folder.

- **Centered outline:** `OutlinedText` no longer draws 16 offset copies (an outline fully outside the letters, which closed the gaps and holes of the digits). The letters are now a vector path (`GlyphLayout.make`: Core Text `CTLine` and `CTFontCreatePathForGlyph`; overlapping contours merged with `Path.normalized(eoFill: false)`), filled first and stroked on top with round joins, so half of the line lies inside and half outside the letters. The line width is `strokeWidth * OutlinedText.centeredFactor` (1.5): the outside part is 0.75 of the old value, the inside part eats 0.75 of it. Layout copies `Text`: one centered line, shrunk to the width and the height of the box when `shrinkToFit`, tracking via `.kern`, the font comes from `ScoreFontFitter.uiFont`, like the measuring and the outlined digits (the built-in rounded heavy style is upright on iOS: SF Rounded has no italic, so `.italic()` never had an effect; a first version of the path drawing added its own slant, which was wrong and was removed). The score gradient follows the real top of the digits and the baseline. Used by all outlined texts (title, scores, names, numbers, stats, team name logo, `StyledText` pieces). Not compiled; Product > Clean Build Folder. If the outline looks too thin or too thick, change `centeredFactor`.

- **Border width:** slider "Border width" (20 to 200 %, 100 % = standard, double tap resets) for every text with a border: "All texts" and the score settings in the Elements tab (`TextStyleSettings.borderWidth`, shared), and the settings of each single text (`PartStyle.borderWidth`, Game Day `ItemStyle.borderWidth`; own value, otherwise the shared one). It is a multiple of the slot's standard width (`SlotStyle.strokeWidth`, 3.5 % of the font size); `EditorProject.variant` sets `strokeWidth *= own ?? shared ?? 1`. `OutlinedText.centeredFactor` stays 1.5, so 100 % looks like the first centered version. The border of a box behind a text (plate) and the team name logo are not covered. Not compiled; Product > Clean Build Folder.

- **Outlined = border without fill:** the "Outlined" style now uses the same drawing code as the border (`OutlinedText(hollow: true)`): no fill, the letters' contour as a centered line (same `GlyphLayout`, same font, same shrink-to-fit) in the text color; its width is the "Line width" slider (the same value as "Border width": 20 to 200 %, `EditorProject.variant` applies it to `hollow` texts too). `HollowText.swift` (`HollowText`, `GlyphOutline`) is removed; delete the file from the Xcode project if it is still there. In "All texts" and in the score settings the slider is called "Border and line width". Not compiled; Product > Clean Build Folder.

- **Move after selecting another item (fix):** with a mouse on the Mac the previously selected logo kept moving after another one was selected. Cause (likely): a drag ended without `onEnded` being called, so `PreviewArea.textDrag` kept the old target. Now `finishGesture()` runs from `onEnded` and also when the `@GestureState gestureTouching` switches back to false (covers cancelled gestures), and `dragText` starts again when the selected item differs from the target of the stored drag. Not compiled; Product > Clean Build Folder.

- **Import overwrote the imported settings (fix, likely cause):** after an import the editor still held the old settings of the active league in memory. Any save by the editor between the import and the reload (for example when the new overlays or sponsors arrived) wrote those old values over the freshly imported ones under the same key, so fonts, text sizes, score fonts, Game Day positions and so on looked "not imported". Now `LeagueScope.storageFrozen` is switched on at the start of `TransferService.apply`; the stores (`LookStore`, `TextLayoutStore`, `GameDaySetupStore`, `GameDayDateStore`, `PlayerStore`, `ScoreStore`, `SavedLookStore`, `ItemGroupStore`) and the home/away team keys do not write while it is on. `EditorView` switches it off after it reloaded the league (a 5 s timer is the safety net). Not compiled; Product > Clean Build Folder.

- **Overlay change keeps moved texts (all post kinds except Game Day):** `selectMask` stores the position of every moved item relative to the content box of the old layout and rebuilds the offsets for the new layout (other format, arrangement or box). Positions that already exist in the new layout are kept. Without an overlay the format returns to 1080x1350 when an overlay is removed.
- **Player first/last name keep their ratio:** both names were shrunk to the frame width on their own, so with another frame only the longer name shrank. `CanvasView.playerNameShrink` applies the stronger shrink to both.

- **Noise reduction fix (blend mode):** the color step used `CIFilter.luminosityBlendMode`, which takes hue/saturation from the *background* and brightness from the *input*. With the blurred copy as input it blurred the brightness and kept the noisy colors (soft image, red fringes at 50 %). It now uses `colorBlendMode` (hue/saturation from the blurred copy, brightness from the original). Checked with a Python simulation on a real photo: the brightness is bit-identical to the original afterwards. The Core Image brightness-noise step is unchanged and was not simulated.

- **Noise reduction range:** the slider's 100 % now equals the former 60 % (tested on a 12800 ISO photo: above that faces, hair and jersey print look smoothed). The ISO hint ("Apply") sets 30 %. Values saved earlier keep their number but act weaker.

- **Multi-selection and dragging (fix, likely cause):** on a mouse the end of a drag could also arrive as a tap on the item under the pointer; in multi-select mode that tap toggled the dragged item out of the selection, so only the others moved (dragging from empty space worked). A tap within 0.4 s of a drag (or its end) is now ignored (`dragMovedAt` in `PreviewArea`).

- **Color tint remembers its color (fix):** switching "Color tint" on always started with the home logo's color (orange for some teams). The last chosen tint color is now stored per kind of post (`KindLook.photoTintLastHex`, optional, saved with the look and the `.scorepost` export) and used when the switch is turned on again, also after an app restart. The same for the "Colored overlay gradient" color (`overlayLastHex`, default dark blue only the first time).
- **Colored overlay gradient was invisible (fix):** the gradient color was only part of the built-in overlay. With your own overlay (PNG) or "No overlay" the switch did nothing. Now `CanvasView` draws the same gradient (`ColorScrim`: same edge, geometry and strength as the built-in one) between the photo and the overlay for every overlay that is not the built-in one; it is in the preview and in the exported image (one render path). Its strength is the Darkness slider in the Style tab, which is now shown while the colored gradient is on. With a custom overlay the gradient follows the arrangement (orientation) of the post. Not compiled; Product > Clean Build Folder.
- **Free rotation, glow and gradient for every element (branch work, step 1):** every text (title, date, time, address, lines, "vs", team names, player parts, statistics) has a "Tilt" slider (-180 to 180 degrees, snaps firmly to 0, 90, 180 and 270 and lightly to the 45 steps in between), a glow (color, size, spread, strength) and a gradient (light at the top, dark at the bottom). Scores have Tilt too. Team logos and sponsors have Tilt and Glow, each with its own color. All new fields are optional, so older looks and `.scorepost` packages stay valid. The selection frame and touch area stay unrotated. The gradient is not drawn for texts with a plate, letter spacing, shadow, icon, side lines or a two-colored title.
- **Text alignment and text box (branch work, step 2):** every text has Align (left, center, right) inside its frame, "Wrap into lines" and "Box width" (width of the frame as a percentage of the layout width, centered on the same point). With wrapping on, the text breaks into lines inside the box, the font size stays and the frame grows or shrinks with the number of lines. Alignment only shows when the text is narrower than its frame, so use Box width to make the frame narrower or wider. Not for scores and not for the address (it has its own two-row rule). Texts with a plate, letter spacing, shadow, icon, side lines or a two-colored title can be aligned but do not wrap. Not combined with the 90 degree rotation of title and subtitle.
- **Slimmer element inspector (branch work, step 3):** every text shows only Size, Color, Style (filled/outlined) and Font; Border (or Line), Layout (rotation, Align, Wrap into lines, Box width, Tilt) and Effects (Glow, Gradient) are collapsed groups that remember whether they are open. Logos and sponsors have one group "Tilt and glow". No change to saved data.
- **Gradient and wrapping for styled Game Day texts (branch work, step 4):** the gradient now also works for texts with a plate, letter spacing, shadow, icon, side lines or a two-colored title. Texts with only letter spacing, capitals and/or a shadow can wrap into lines like plain texts. Texts with a plate, an icon, side lines or a two-colored last word still do not wrap (the switch has no effect there).
- **Scores use the same style system as every other text (branch work, step 5):** each score now has the groups Layout (Tilt) and Effects (Glow, Gradient) like all other elements, with its own glow size, spread, strength and gradient amount (before, these were shared by both scores). The color, filled/outlined and box color of each score are stored in the part style of that score. Saved looks and settings of older versions are converted automatically the first time they are loaded, and the old fields are cleared. Glow now starts white for scores (older glows keep their color). Size, font, box on/off and border stay shared by both scores.
- **Border around logos and sponsors:** team logos and sponsors (PNG with transparency) can get a border in any color (white by default) that follows the shape of the image, with an adjustable width. It is in the group "Border, tilt and glow". For logos with a solid background the border follows the outer edge of that background. Teams without a logo (name shown instead) have no border. The border adds to the size of the logo, so it can reach past the frame of a large logo.
- **Shorter inspectors on the iPhone (branch work, step 6):** the Game Day text options (capitals, shadow, lines, spacing, icon, box behind the text, last-word color) are now in one collapsed group "Decoration"; "Effects" is called "Glow and gradient" so the two are not mixed up; Filled/Outlined and the color are in one row; the "Looks" group of the Style tab starts collapsed.
- **Library moved into the Settings (branch work, step 7):** the Create/Library tab bar at the bottom is gone, which gives the panel about 15 percent more room on the iPhone. The Library (teams, logos, sponsors, overlays, icons, fonts, export and import) opens from the gear icon > Settings > "Library" and has a "Done" button that goes back to the editor. Technically it is still a tab of a TabView with the tab bar hidden, so teams, overlays and sponsors are reloaded when the editor comes back. The hints that said "Library tab" and the intro tour were updated. The Quick/Design switch on the iPad now has the whole toolbar to itself.
- **Undo, redo and compare in the grip row (branch work, step 8):** the row under the preview is gone. `EditBar` is now a small capsule left of the panel grip (`ControlsPanel.handle`) in Design mode: undo, redo and an eye that shows the original photo while it is held. It first floated over the preview and covered texts at the bottom, so it moved next to the grip, which costs almost no height.
- **Selection frame turns with Tilt:** `EditorProject.MoveItem` got `angle` (the free rotation of a one-slot element); `PreviewArea` applies `.rotationEffect` to the frame. Groups (both logos) stay upright; tapping still uses the unrotated frame.
- **Wrap switch only where it works:** Game Day texts with a plate, icon, side lines or two-colored word (`ItemStyle.canWrap == false`) and the address no longer show "Wrap into lines" (`canWrapText(_:)` in `ControlsPanel`).
- **Scores, tidier:** "Score size (both)" stays on top; font, colored box and border of both scores moved into the folding group "Font, box and border (both)" (`element.scoreshared`). The size slider of a sponsor stays on top of its inspector like the size of a text.
- **Export contains saved looks and item groups:** `TransferService.settingKeys` got `ScorePost.savedLooks` and `ScorePost.itemGroups`, so both travel with a package (older packages simply do not have them; the package format stays 1).
- **Match tab:** the photo is still moved and zoomed in the Photo and Match tabs (decision from before, see the line about "Photo moving stays as before").
- What's New and the review notes (`/tmp/ScorePost_AppStore_Text.txt`) were brought up to date: logo/sponsor outline, scores, tidier controls, floating buttons, Library in the Settings, exported looks. Not compiled; Product > Clean Build Folder.
- **Copy style and layout (Halftime and Final):** the menu "Copy style to..." in the Style tab, under Looks, got a second entry for Halftime and Final, "Copy style and layout to ...". On top of the style it copies the overlay, arrangement, logo sizes, separator, sponsor sizes, groups and the positions of all elements (`EditorProject.copyStyleAndLayout(to:)`; the keys of `textOffsets` change from `halftime|` to `final|` and back). Title text, teams, scores and the sponsors themselves stay. Not offered for Game Day and Player, which keep their own layout.
