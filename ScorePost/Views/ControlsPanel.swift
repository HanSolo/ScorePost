//
//  ControlsPanel.swift
//  ScorePost
//
//  The area below the preview: one tool at a time, chosen in a bar at the bottom.
//  Photo | Match | Style | Elements   (Quick mode: Photo | Match)
//  Style and Elements move things in the preview by dragging; Photo pans and zooms the photo.
//  The panels live in ControlsPanel (shell, photo), MatchPanel, StylePanel and ElementsPanel.
//

import SwiftUI
import PhotosUI


enum EditorTool: String, CaseIterable, Identifiable {
    case photo, match, style, elements

    var id: String { rawValue }

    var title: String {
        switch self {
            case .photo    : return "Photo"
            case .match    : return "Match"
            case .style    : return "Style"
            case .elements : return "Elements"
        }
    }

    var icon: String {
        switch self {
            case .photo    : return "photo"
            case .match    : return "sportscourt"
            case .style    : return "paintpalette"
            case .elements : return "textformat"
        }
    }

    /// Dragging in the preview moves items (not the photo).
    var movesItems: Bool { self == .style || self == .elements }
}


struct ControlsPanel: View {
    @Bindable var project      : EditorProject
    @Binding  var photoItem    : PhotosPickerItem?
    let pickTeam               : (TeamSide) -> Void
    let pickMask               : () -> Void
    let pickSponsor            : () -> Void
    let pickSponsor2           : () -> Void
    let pickFile               : () -> Void
    /// false: "Quick" mode with only photo and match. true: all tools.
    let designMode             : Bool
    /// The Save button sits at the right end of the tool bar (nil = not shown here).
    var onSave                 : (() -> Void)? = nil
    var saving                 : Bool = false

    /// Height of the panel: 0 small, 1 medium, 2 large (drag the handle or tap it); remembered.
    @AppStorage("ScorePost.panelSize") private var panelSize: Int = 0
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var tool: EditorTool = .photo
    @FocusState var focused: Bool

    var fontManager: FontManager { .shared }

    var overlayName: String {
        switch project.maskChoice {
            case .builtIn          : return "Built-in"
            case .noOverlay        : return "None"
            case .custom(let mask) : return mask.name
        }
    }

    /// Each kind of post has its own photo, so the button says which one it changes.
    var photoName: String {
        switch project.template.kind {
            case .halftime : return "halftime photo"
            case .final    : return "final photo"
            case .gameDay  : return "game day photo"
            case .player   : return "player photo"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            handle
            ScrollView {
                panel
                    .padding(.horizontal)
                    .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .frame(height: panelHeight)

            Divider()
            toolBar
        }
        .animation(.easeInOut(duration: 0.2), value: panelSize)
        .onAppear { project.movingTexts = tool.movesItems }
        .onChange(of: tool) { _, newTool in
            focused = false
            project.movingTexts = newTool.movesItems
        }
        // Tapping an item in the preview while the Style tab is open: its inspector is in the Elements tab
        .onChange(of: project.selectedTarget) { _, newTarget in
            if newTarget != nil && tool == .style && designMode { tool = .elements }
        }
        .onChange(of: designMode) { _, _ in
            if !visibleTools.contains(tool) { tool = .photo }
        }
        .onChange(of: project.format) { _, _ in project.clampTransform() }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = false }.fontWeight(.bold)
            }
        }
    }

    // MARK: - Tool bar

    /// Quick mode: photo and match. Design mode: everything.
    var visibleTools: [EditorTool] {
        EditorTool.allCases.filter { (item: EditorTool) -> Bool in
            designMode || item == .photo || item == .match
        }
    }

    var panelHeight: CGFloat {
        let sizes: [CGFloat] = sizeClass == .compact ? [220, 300, 380] : [220, 380, 540]
        return sizes[min(max(panelSize, 0), 2)]
    }

    /// The grip above the panel: drag up or down to make the panel taller or smaller (a tap does nothing:
    /// quick taps on the arrow buttons above it used to hit it by accident).
    var handle: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.5))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 12).onEnded { (value: DragGesture.Value) in
                if value.translation.height < -20 { panelSize = min(2, panelSize + 1) }
                else if value.translation.height > 20 { panelSize = max(0, panelSize - 1) }
            })
            .accessibilityLabel("Resize the panel")
    }

    var toolBar: some View {
        HStack(spacing: 0) {
            ForEach(visibleTools) { (item: EditorTool) in
                Button { tool = item } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon).font(.title3)
                        Text(item.title).font(.caption2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundStyle(tool == item ? Color.accentColor : Color.secondary)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            if let onSave {
                // A filled capsule: clearly an action, not a tab (the accent color marks the selected tab).
                // On the iPhone only the symbol, so the five tabs keep their room.
                let compact: Bool = sizeClass == .compact
                Button(action: onSave) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.down").font(.subheadline.weight(.semibold))
                        if !compact {
                            Text("Save").font(.subheadline.weight(.semibold)).lineLimit(1)
                        }
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, compact ? 12 : 14)
                    .padding(.vertical, 9)
                    .background(Capsule().fill(saving ? Color.gray : Color.accentColor))
                    .contentShape(Capsule())
                    .fixedSize()
                }
                .buttonStyle(.plain)
                .disabled(saving)
                .padding(.horizontal, compact ? 6 : 8)
                .accessibilityLabel("Save to Photos")
            }
        }
        .background(.bar)
    }

    @ViewBuilder
    var panel: some View {
        switch tool {
            case .photo    : photoPanel
            case .match    : matchPanel
            case .style    : stylePanel
            case .elements : elementsPanel
        }
    }

    // MARK: - Photo

    var photoPanel: some View {
        // Evaluated here: the PhotosPicker label closure is Sendable and must not touch the project
        let pickerTitle = project.photo == nil ? "Select \(photoName)" : "Change \(photoName)"
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    Label(pickerTitle, systemImage: "photo")
                }
                Spacer()
                Button("Reset zoom", systemImage: "arrow.counterclockwise") {
                    project.transform = PhotoTransform()
                    project.commitTransform()
                }
                .labelStyle(.iconOnly)
                .disabled(project.photo == nil)
                Button("Remove", systemImage: "trash", role: .destructive) {
                    project.setPhoto(nil)
                }
                .labelStyle(.iconOnly)
                .disabled(project.photo == nil)
            }

            Button { pickFile() } label: {
                Label("From Files or camera folder…", systemImage: "folder")
            }

            caption("Drag the preview to move the photo, pinch to zoom in or out, double-tap to reset.")

            photoLight

            if project.template.kind == .gameDay {
                caption(project.homeTeam == nil
                        ? "Choose the home team (Match) to save this photo for it."
                        : "The photo is saved for \(project.homeTeam!.name) and used automatically next time.")
            }
        }
    }

    // MARK: - Brightness and contrast (also in Quick mode: halls are often dark)

    var photoLight: some View {
        VStack(alignment: .leading, spacing: 4) {
            sizeSlider("Brightness", value: Binding(get: { project.photoBrightness },
                                                    set: { (value: Double) in project.photoBrightness = value }),
                       range: -1...1, reset: 0.0)
            sizeSlider("Contrast", value: Binding(get: { project.photoContrast },
                                                  set: { (value: Double) in project.photoContrast = value }),
                       range: -1...1, reset: 0.0)
            if let iso = project.photoISO, iso >= 6400, project.photoDenoise == 0 {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("ISO \(iso): this photo may be noisy. Noise reduction can help.")
                        .font(.caption)
                    Spacer(minLength: 4)
                    Button("Apply") { project.photoDenoise = 0.3 }
                        .font(.caption.weight(.semibold))
                        .buttonStyle(.bordered)
                }
            }
            sizeSlider("Noise reduction", value: Binding(get: { project.photoDenoise },
                                                         set: { (value: Double) in project.photoDenoise = value }),
                       range: 0...1, reset: 0.0)
            HStack {
                caption("Saved for this kind of post. +1 is one stop brighter; very bright spots can clip. Noise reduction is for high-ISO photos; too much makes them soft.")
                Spacer()
                Button("Reset") {
                    project.photoBrightness = 0
                    project.photoContrast = 0
                    project.photoDenoise = 0
                }
                .font(.footnote)
                .disabled(project.photoBrightness == 0 && project.photoContrast == 0 && project.photoDenoise == 0)
            }
        }
        .disabled(project.photo == nil)
    }

    // MARK: - Photo look (black and white, tint, overlay color)

    var photoLook: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Black and white", isOn: Binding(get: { project.photoMono }, set: { (on: Bool) in project.photoMono = on }))
            Toggle("Color tint", isOn: Binding(
                get: { project.photoTintHex != nil },
                set: { (on: Bool) in project.photoTintHex = on ? (project.photoTintLastHex ?? project.homeLogoColorHex() ?? "#1E6BFF") : nil }))
            if project.photoTintHex != nil {
                HStack {
                    ColorPicker("Tint color", selection: Binding(
                        get: { Color(hex: project.photoTintHex ?? "#1E6BFF") },
                        set: { (color: Color) in project.photoTintHex = color.hexString }))
                    Button("From logo") { if let hex = project.homeLogoColorHex() { project.photoTintHex = hex } }
                        .font(.caption)
                        .disabled(project.homeLogoColorHex() == nil)
                }
                let tintBinding: Binding<Double> = Binding<Double>(get: { project.photoTintAmount },
                                                                   set: { (value: Double) in project.photoTintAmount = value })
                sizeSlider("Strength", value: tintBinding, range: 0.1...1.0, reset: 0.6)
            }
            Toggle("Colored overlay gradient", isOn: Binding(
                get: { project.overlayHex != nil },
                set: { (on: Bool) in project.overlayHex = on ? (project.overlayLastHex ?? "#0A1E50") : nil }))
            if project.overlayHex != nil {
                ColorPicker("Overlay color", selection: Binding(
                    get: { Color(hex: project.overlayHex ?? "#0A1E50") },
                    set: { (color: Color) in project.overlayHex = color.hexString }))
            }
            caption("The look is saved for this kind of post. With your own overlay or without one, the gradient is drawn between the photo and the overlay; its strength is the Darkness slider in the Style tab.")
        }
    }


    // MARK: - Player of the match (names, number, statistics)

    var playerFields: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                TextField("First name", text: $project.player.firstName)
                    .textFieldStyle(.roundedBorder).autocorrectionDisabled().focused($focused)
                TextField("Last name", text: $project.player.lastName)
                    .textFieldStyle(.roundedBorder).autocorrectionDisabled().focused($focused)
                TextField("No.", text: $project.player.number)
                    .textFieldStyle(.roundedBorder).autocorrectionDisabled().focused($focused)
                    .keyboardType(.numberPad)
                    .frame(width: 64)
            }
            Stepper("Statistics: \(project.player.statCount)", value: $project.player.statCount, in: 0...6)
            ForEach(0..<project.player.statCount, id: \.self) { (index: Int) in
                HStack(spacing: 8) {
                    TextField("Value", text: Binding(get: { project.player.value(index) },
                                                     set: { (text: String) in project.player.setValue(text, at: index) }))
                        .textFieldStyle(.roundedBorder).autocorrectionDisabled().focused($focused)
                    TextField("Label", text: Binding(get: { project.player.label(index) },
                                                     set: { (text: String) in project.player.setLabel(text, at: index) }))
                        .textFieldStyle(.roundedBorder).autocorrectionDisabled().focused($focused)
                }
            }
            caption("Each statistic shows the value above its label. All statistics have the same size. Labels, names and numbers are saved per league.")
        }
    }

    /// The controls of one text of a post: size, color, filled/outlined look, border, font and (if wanted) rotation.
    /// The same controls for every text of every kind of post.
    func partControls<Extra: View>(key: String, fallback: Double, range: ClosedRange<Double>,
                                          sizeBinding: Binding<Double>? = nil,
                                          rotatable: Bool = false,
                                          reset: Double = 1.0,
                                          @ViewBuilder extra: () -> Extra) -> some View {
        let inner: Extra = extra()
        let size: Binding<Double> = sizeBinding ?? Binding<Double>(
            get: { project.partLook(key).scale ?? fallback },
            set: { (value: Double) in
                var style: PartStyle = project.partLook(key)
                style.scale = value
                project.setPartLook(style, key: key)
            })
        let outlined: Binding<Bool> = Binding<Bool>(
            get: { project.partLook(key).outlined ?? (project.textSettings.textOutlined == true) },
            set: { (value: Bool) in
                var style: PartStyle = project.partLook(key)
                style.outlined = value
                project.setPartLook(style, key: key)
            })
        let font: Binding<String?> = Binding<String?>(
            get: { project.partLook(key).fontName },
            set: { (value: String?) in
                var style: PartStyle = project.partLook(key)
                style.fontName = value
                project.setPartLook(style, key: key)
            })
        let colorBinding: Binding<Color> = Binding<Color>(
            get: { Color(hex: project.partLook(key).fillHex ?? project.textSettings.fillHex) },
            set: { (value: Color) in
                var style: PartStyle = project.partLook(key)
                style.fillHex = value.hexString
                project.setPartLook(style, key: key)
            })
        let borderOn: Binding<Bool> = Binding<Bool>(
            get: { project.partLook(key).border ?? project.textSettings.outline },
            set: { (value: Bool) in
                var style: PartStyle = project.partLook(key)
                style.border = value == project.textSettings.outline ? nil : value
                project.setPartLook(style, key: key)
            })
        let borderColor: Binding<Color> = Binding<Color>(
            get: { Color(hex: project.partLook(key).strokeHex ?? project.textSettings.strokeHex) },
            set: { (value: Color) in
                var style: PartStyle = project.partLook(key)
                style.strokeHex = value.hexString
                project.setPartLook(style, key: key)
            })
        let borderWidth: Binding<Double> = Binding<Double>(
            get: { project.partLook(key).borderWidth ?? project.textSettings.borderWidth ?? 1.0 },
            set: { (value: Double) in
                var style: PartStyle = project.partLook(key)
                style.borderWidth = abs(value - (project.textSettings.borderWidth ?? 1.0)) < 0.005 ? nil : value
                project.setPartLook(style, key: key)
            })
        let turns: Binding<Int> = Binding<Int>(
            get: { ((project.partLook(key).turns ?? 0) % 4 + 4) % 4 },
            set: { (value: Int) in
                var style: PartStyle = project.partLook(key)
                style.turns = value == 0 ? nil : value
                project.setPartLook(style, key: key)
            })
        return VStack(alignment: .leading, spacing: 10) {
                sizeSlider("Size", value: size, range: range, reset: reset)
                if rotatable {
                    Picker("Rotation", selection: turns) {
                        Text("0°").tag(0)
                        Text("90°").tag(1)
                        Text("180°").tag(2)
                        Text("270°").tag(3)
                    }
                    .pickerStyle(.segmented)
                }
                HStack(spacing: 8) {
                    Text("Color")
                    Spacer(minLength: 8)
                    if project.partLook(key).fillHex != nil {
                        Button("Use shared color") {
                            var style: PartStyle = project.partLook(key)
                            style.fillHex = nil
                            project.setPartLook(style, key: key)
                        }
                        .font(.caption)
                    }
                    ColorPicker("Color", selection: colorBinding, supportsOpacity: false).labelsHidden()
                }
                Picker("Style", selection: outlined) {
                    Text("Filled").tag(false)
                    Text("Outlined").tag(true)
                }
                .pickerStyle(.segmented)
                if !outlined.wrappedValue {
                    HStack(spacing: 8) {
                        Text("Border")
                        Spacer(minLength: 8)
                        if project.partLook(key).strokeHex != nil {
                            Button("Use shared color") {
                                var style: PartStyle = project.partLook(key)
                                style.strokeHex = nil
                                project.setPartLook(style, key: key)
                            }
                            .font(.caption)
                        }
                        ColorPicker("Border color", selection: borderColor, supportsOpacity: false)
                            .labelsHidden()
                            .disabled(!borderOn.wrappedValue)
                        Toggle("Border", isOn: borderOn).labelsHidden()
                    }
                }
                if outlined.wrappedValue || borderOn.wrappedValue {
                    sizeSlider(outlined.wrappedValue ? "Line width" : "Border width", value: borderWidth,
                               range: 0.2...2.0, reset: project.textSettings.borderWidth ?? 1.0)
                }
                HStack(spacing: 8) {
                    Text("Font")
                    Spacer(minLength: 8)
                    fontMenu(label: fontLabel(font.wrappedValue, same: "Default")) {
                        Picker("Font", selection: font) {
                            Text("Default").tag(String?.none)
                            Text("System").tag(String?.some(""))
                            ForEach(fontManager.allFonts) { Text($0.displayName).tag(String?.some($0.postScriptName)) }
                        }
                    }
                }
                inner
            }
    }

    /// Gradient in the digits of one score (lighter at the top, darker at the bottom, around the digit color).
    func gradientRow(_ title: String, home: Bool) -> some View {
        let on: Binding<Bool> = outlinedBinding(home ? \.homeScoreGradient : \.awayScoreGradient)
        return HStack(spacing: 12) {
            Text("\(title) gradient").frame(width: 110, alignment: .leading)
            Toggle("\(title) gradient", isOn: on).labelsHidden()
            Spacer()
        }
    }

    /// Glow of one score: on/off and its color (default orange-red).
    func glowRow(_ title: String, home: Bool) -> some View {
        let hexBinding: Binding<String?> = Binding<String?>(
            get: { home ? project.textSettings.homeScoreGlowHex : project.textSettings.awayScoreGlowHex },
            set: { (value: String?) in
                var settings: TextStyleSettings = project.textSettings
                if home { settings.homeScoreGlowHex = value } else { settings.awayScoreGlowHex = value }
                project.textSettings = settings
            })
        let on: Binding<Bool> = Binding<Bool>(
            get: { hexBinding.wrappedValue != nil },
            set: { (value: Bool) in hexBinding.wrappedValue = value ? (hexBinding.wrappedValue ?? "#FF3B1F") : nil })
        let color: Binding<Color> = Binding<Color>(
            get: { Color(hex: hexBinding.wrappedValue ?? "#FF3B1F") },
            set: { (value: Color) in hexBinding.wrappedValue = value.hexString })
        return HStack(spacing: 12) {
            Text("\(title) glow").frame(width: 90, alignment: .leading)
            Toggle("\(title) glow", isOn: on).labelsHidden()
            ColorPicker("\(title) glow color", selection: color, supportsOpacity: false)
                .labelsHidden()
                .disabled(!on.wrappedValue)
            Spacer()
        }
    }

    func glowBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Double?>, default fallback: Double) -> Binding<Double> {
        Binding<Double>(
            get: { project.textSettings[keyPath: keyPath] ?? fallback },
            set: { (value: Double) in
                var settings: TextStyleSettings = project.textSettings
                settings[keyPath: keyPath] = value
                project.textSettings = settings
            })
    }

    /// One score: filled or outlined, the digit color and, with a box, the box color.
    func scoreRow(_ title: String, home: Bool, boxOn: Bool) -> some View {
        HStack(spacing: 12) {
            Text(title).frame(width: 56, alignment: .leading)
            if boxOn {
                Spacer()
            } else {
                Picker(title, selection: outlinedBinding(home ? \.homeScoreOutlined : \.awayScoreOutlined)) {
                    Text("Filled").tag(false)
                    Text("Outlined").tag(true)
                }
                .pickerStyle(.segmented)
            }
            Image(systemName: "textformat").foregroundStyle(.secondary)
            ColorPicker("\(title) color", selection: ownScoreColorBinding(home: home), supportsOpacity: false)
                .labelsHidden()
            if boxOn {
                Image(systemName: "square.fill").foregroundStyle(.secondary)
                ColorPicker("\(title) box color", selection: ownScoreBoxBinding(home: home), supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }
    // MARK: - Helpers

    /// Display name of a font choice; nil means "same as" the other font.
    func fontLabel(_ name: String?, same: String?) -> String {
        guard let name else { return same ?? "System" }
        if name.isEmpty { return "System" }
        return fontManager.allFonts.first { $0.postScriptName == name }?.displayName ?? name
    }

    /// A font menu whose label stays on one line; a long font name is shortened in the middle.
    func fontMenu<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        Menu {
            content()
        } label: {
            HStack(spacing: 4) {
                Text(label).lineLimit(1).truncationMode(.middle)
                Image(systemName: "chevron.up.chevron.down").font(.caption2)
            }
            .frame(maxWidth: 210, alignment: .trailing)
        }
    }

    /// A hint: a small button that shows the text in a popover.
    func caption(_ text: String) -> some View {
        InfoNote(text: text)
    }

    func colorBinding(_ keyPath: WritableKeyPath<TextStyleSettings, String>) -> Binding<Color> {
        Binding(get: { Color(hex: project.textSettings[keyPath: keyPath]) },
                set: { project.textSettings[keyPath: keyPath] = $0.hexString })
    }

    /// Width of the border of all texts, as a multiple of the standard width (stored as nil while it is 1).
    var sharedBorderWidth: Binding<Double> {
        Binding<Double>(get: { project.textSettings.borderWidth ?? 1.0 },
                        set: { (value: Double) in
                            var settings: TextStyleSettings = project.textSettings
                            settings.borderWidth = abs(value - 1.0) < 0.005 ? nil : value
                            project.textSettings = settings
                        })
    }

    /// An on/off switch stored as an optional flag in the text style (nil = off).
    func outlinedBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Bool?>) -> Binding<Bool> {
        Binding(get: { project.textSettings[keyPath: keyPath] == true },
                set: { on in
                    var settings: TextStyleSettings = project.textSettings
                    settings[keyPath: keyPath] = on
                    project.textSettings = settings
                })
    }

    /// Digit color of one score; falls back to the shared score color.
    func ownScoreColorBinding(home: Bool) -> Binding<Color> {
        Binding(get: {
                    let settings: TextStyleSettings = project.textSettings
                    let own: String? = home ? settings.homeScoreFillHex : settings.awayScoreFillHex
                    return Color(hex: own ?? settings.scoreFillHex ?? settings.fillHex)
                },
                set: { newColor in
                    var settings: TextStyleSettings = project.textSettings
                    if home { settings.homeScoreFillHex = newColor.hexString } else { settings.awayScoreFillHex = newColor.hexString }
                    project.textSettings = settings
                })
    }

    /// Box color of one score; falls back to the shared box color.
    func ownScoreBoxBinding(home: Bool) -> Binding<Color> {
        Binding(get: {
                    let settings: TextStyleSettings = project.textSettings
                    let own: String? = home ? settings.homeScoreBoxHex : settings.awayScoreBoxHex
                    return Color(hex: own ?? settings.scoreBoxHex ?? "#FFE600")
                },
                set: { newColor in
                    var settings: TextStyleSettings = project.textSettings
                    if home { settings.homeScoreBoxHex = newColor.hexString } else { settings.awayScoreBoxHex = newColor.hexString }
                    project.textSettings = settings
                })
    }

    /// Switching the box on also makes the digits black if the user has not chosen a digit color yet.
    var scoreBoxBinding: Binding<Bool> {
        Binding(get: { project.textSettings.scoreBox == true },
                set: { on in
                    var settings = project.textSettings
                    settings.scoreBox = on
                    if on, settings.scoreFillHex == nil { settings.scoreFillHex = "#000000" }
                    project.textSettings = settings
                })
    }

    /// A size stored as an optional (nil = 100 %).
    func scaleBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Double?>) -> Binding<Double> {
        Binding<Double>(
            get: { project.textSettings[keyPath: keyPath] ?? 1.0 },
            set: { (newValue: Double) in project.textSettings[keyPath: keyPath] = newValue }
        )
    }

    /// Slider row with label, value in percent and a reset button (the same everywhere in the app).
    func sizeSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, reset: Double = 1.0) -> some View {
        ParamSlider(title: title, value: value, range: range, reset: reset)
    }

    func teamButton(_ side: TeamSide, _ team: TeamRef?) -> some View {
        Button { pickTeam(side) } label: {
            HStack(spacing: 6) {
                if let team, let image = LogoStore.shared.image(named: team.logoFileName) {
                    Image(uiImage: image).resizable().scaledToFit().frame(width: 28, height: 28)
                } else {
                    Image(systemName: "shield")
                }
                Text(team?.name ?? side.title).lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
    }

    func scoreField(_ label: String, value: Binding<Int>) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.caption).lineLimit(1)
            HStack(spacing: 6) {
                TextField("0", value: value, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 64)
                    .focused($focused)
                    .selectAllOnEdit()
                Stepper("", value: value, in: 0...199).labelsHidden()
            }
        }
    }
}
