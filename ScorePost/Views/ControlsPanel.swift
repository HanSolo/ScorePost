//
//  ControlsPanel.swift
//  ScorePost
//
//  The area below the preview: one tool at a time, chosen in a bar of icons at the bottom.
//  Photo | Match | Layout | Text | Output
//  While the Layout tool is active, dragging in the preview moves texts and logos instead of the photo.
//

import SwiftUI
import PhotosUI


enum EditorTool: String, CaseIterable, Identifiable {
    case photo, match, layout, text, design, output

    var id: String { rawValue }

    var title: String {
        switch self {
            case .photo  : return "Photo"
            case .match  : return "Match"
            case .layout : return "Layout"
            case .text   : return "Text"
            case .design : return "Design"
            case .output : return "Settings"
        }
    }

    var icon: String {
        switch self {
            case .photo  : return "photo"
            case .match  : return "sportscourt"
            case .layout : return "rectangle.3.group"
            case .text   : return "textformat"
            case .design : return "paintpalette"
            case .output : return "gearshape"
        }
    }
}


struct ControlsPanel: View {
    @Bindable var project      : EditorProject
    @Binding  var photoItem    : PhotosPickerItem?
    @Binding  var showSafeZone : Bool
    @Binding  var exportAsJPEG : Bool
    let pickTeam               : (TeamSide) -> Void
    let pickMask               : () -> Void
    let pickSponsor            : () -> Void
    let pickSponsor2           : () -> Void
    let pickFile               : () -> Void
    /// false: "Quick" mode with only photo, match and output. true: all tools.
    let designMode             : Bool
    /// The Save button sits at the right end of the tool bar (nil = not shown here).
    var onSave                 : (() -> Void)? = nil
    var saving                 : Bool = false

    /// Height of the panel: 0 small, 1 medium, 2 large (drag the handle or tap it); remembered.
    @AppStorage("ScorePost.panelSize") private var panelSize: Int = 0
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var tool: EditorTool = .photo
    @State private var textPage: TextPage = .texts
    @FocusState private var focused: Bool

    private var fontManager: FontManager { .shared }

    private var overlayName: String {
        switch project.maskChoice {
            case .builtIn          : return "Built-in"
            case .noOverlay        : return "None"
            case .custom(let mask) : return mask.name
        }
    }

    /// Each kind of post has its own photo, so the button says which one it changes.
    private var photoName: String {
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
        .onAppear { project.movingTexts = tool == .layout || tool == .design }
        .onChange(of: tool) { _, newTool in
            focused = false
            project.movingTexts = newTool == .layout || newTool == .design
        }
        .onChange(of: designMode) { _, _ in
            if !visibleTools.contains(tool) { tool = .photo }
        }
        .onChange(of: project.format) { _, _ in project.clampTransform() }
        .onChange(of: project.template.kind) { _, newKind in
            if newKind != .gameDay && tool == .design { tool = .photo }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") { focused = false }.fontWeight(.bold)
            }
        }
    }

    // MARK: - Tool bar

    /// Quick mode: photo, match and output. Design mode: everything, and the Design tab only for the Game Day post.
    private var visibleTools: [EditorTool] {
        EditorTool.allCases.filter { (item: EditorTool) -> Bool in
            if !designMode { return item == .photo || item == .match || item == .output }
            return item != .design || project.template.kind == .gameDay
        }
    }

    private var panelHeight: CGFloat {
        let sizes: [CGFloat] = sizeClass == .compact ? [220, 300, 380] : [220, 380, 540]
        return sizes[min(max(panelSize, 0), 2)]
    }

    /// The grip above the panel: drag up or down, or tap, to make the panel taller or smaller.
    private var handle: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.5))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 7)
            .contentShape(Rectangle())
            .onTapGesture { panelSize = (panelSize + 1) % 3 }
            .gesture(DragGesture(minimumDistance: 12).onEnded { (value: DragGesture.Value) in
                if value.translation.height < -20 { panelSize = min(2, panelSize + 1) }
                else if value.translation.height > 20 { panelSize = max(0, panelSize - 1) }
            })
            .accessibilityLabel("Resize the panel")
    }

    private var toolBar: some View {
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
    private var panel: some View {
        switch tool {
            case .photo  : photoPanel
            case .match  : matchPanel
            case .layout : layoutPanel
            case .text   : textPanel
            case .design : GameDayStylePanel(project: project, focused: $focused)
            case .output : outputPanel
        }
    }

    // MARK: - Photo

    private var photoPanel: some View {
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

            if designMode { photoLook }

            if project.template.kind == .gameDay {
                caption(project.homeTeam == nil
                        ? "Choose the home team (Match) to save this photo for it."
                        : "The photo is saved for \(project.homeTeam!.name) and used automatically next time.")
            }
        }
    }

    // MARK: - Brightness and contrast (also in Quick mode: halls are often dark)

    private var photoLight: some View {
        VStack(alignment: .leading, spacing: 4) {
            sizeSlider("Brightness", value: Binding(get: { project.photoBrightness },
                                                    set: { (value: Double) in project.photoBrightness = value }),
                       range: -1...1, reset: 0.0)
            sizeSlider("Contrast", value: Binding(get: { project.photoContrast },
                                                  set: { (value: Double) in project.photoContrast = value }),
                       range: -1...1, reset: 0.0)
            HStack {
                caption("Saved for this kind of post. +1 is one stop brighter; very bright spots can clip.")
                Spacer()
                Button("Reset") {
                    project.photoBrightness = 0
                    project.photoContrast = 0
                }
                .font(.footnote)
                .disabled(project.photoBrightness == 0 && project.photoContrast == 0)
            }
        }
        .disabled(project.photo == nil)
    }

    // MARK: - Photo look (black and white, tint, overlay color)

    private var photoLook: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
            Text("Photo look").font(.headline)
            Toggle("Black and white", isOn: Binding(get: { project.photoMono }, set: { (on: Bool) in project.photoMono = on }))
            Toggle("Color tint", isOn: Binding(
                get: { project.photoTintHex != nil },
                set: { (on: Bool) in project.photoTintHex = on ? (project.homeLogoColorHex() ?? "#1E6BFF") : nil }))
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
                HStack {
                    Text("Strength")
                    Slider(value: tintBinding, in: 0.1...1.0)
                }
                .resetOnDoubleTap(tintBinding, to: 0.6)
            }
            Toggle("Colored overlay gradient", isOn: Binding(
                get: { project.overlayHex != nil },
                set: { (on: Bool) in project.overlayHex = on ? "#0A1E50" : nil }))
            if project.overlayHex != nil {
                ColorPicker("Overlay color", selection: Binding(
                    get: { Color(hex: project.overlayHex ?? "#0A1E50") },
                    set: { (color: Color) in project.overlayHex = color.hexString }))
            }
            caption("The look is saved for this kind of post. The overlay color applies to the built-in overlay.")
        }
    }

    // MARK: - Match (teams, scores or game day details)

    private var matchPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if project.template.kind != .player {
                HStack(spacing: 10) {
                    teamButton(.home, project.homeTeam)
                    teamButton(.away, project.awayTeam)
                }
            }

            HStack(spacing: 8) {
                TextField("Title", text: $project.title)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
                if project.hasCustomTitle {
                    Button { project.resetTitle() } label: { Image(systemName: "arrow.counterclockwise") }
                        .accessibilityLabel("Reset title")
                }
            }

            if project.template.kind == .player {
                playerFields
            } else if project.template.kind == .gameDay {
                DatePicker("Date & time", selection: $project.date)
                TextField("Address", text: $project.address, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
                    .onChange(of: project.address) { _, _ in project.saveAddress() }
                caption("Layout and address are saved for the home team.")
            } else {
                HStack(alignment: .bottom, spacing: 12) {
                    scoreField(project.homeTeam?.city.isEmpty == false ? project.homeTeam!.city : "Home",
                               value: $project.homeScore)
                    Text(":").font(.title2)
                    scoreField(project.awayTeam?.city.isEmpty == false ? project.awayTeam!.city : "Opponent",
                               value: $project.awayScore)
                }
                .frame(maxWidth: .infinity)
                caption("\(project.template.name) score and title. They are saved, also when the app is closed.")
            }
        }
    }

    // MARK: - Player of the match (names, number, statistics)

    private var playerFields: some View {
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

    // MARK: - Layout (overlay, arrangement, elements)

    private var layoutPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Button { pickMask() } label: {
                    HStack {
                        Image(systemName: "square.on.square")
                        Text("Overlay: \(overlayName)").lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)

                Picker("Format", selection: $project.format) {
                    ForEach(project.availableFormats) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)
                .disabled(project.availableFormats.count < 2)
            }

            // How dark the built-in overlay makes the photo
            if case .builtIn = project.maskChoice {
                sizeSlider("Darkness", value: $project.overlayDim, range: 0...1, reset: project.template.kind == .gameDay ? 0.4 : 1.0)
            }

            if project.template.kind == .player {
                if project.customMask == nil {
                    HStack {
                        Text("Arrangement")
                        Spacer()
                        Picker("Layout", selection: $project.orientation) {
                            ForEach(LayoutOrientation.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                } else {
                    caption("Arrangement: \(project.orientation.title.lowercased()), set by the overlay.")
                }
            } else if project.template.kind == .gameDay {
                Picker("Logo placement", selection: $project.logosFree) {
                    Text("Grouped").tag(false)
                    Text("Free").tag(true)
                }
                .pickerStyle(.segmented)
                Picker("Logos", selection: $project.logosVertical) {
                    Text("Side by side").tag(false)
                    Text("Stacked").tag(true)
                }
                .pickerStyle(.segmented)
                if project.logosFree {
                    caption("Free: drag each logo in the preview. Side by side or stacked sets where they start.")
                }
            } else if project.customMask == nil {
                HStack {
                    Text("Arrangement")
                    Spacer()
                    Picker("Layout", selection: $project.orientation) {
                        ForEach(LayoutOrientation.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
            } else {
                caption("Arrangement: \(project.orientation.title.lowercased()), set by the overlay.")
            }

            // Switch the elements of the post on and off
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
                if project.template.kind != .player { Toggle("Logos", isOn: $project.showLogos) }
                Toggle("Title", isOn: $project.showTitle)
                if project.template.kind == .player {
                    EmptyView()
                } else if project.template.kind == .gameDay {
                    Toggle("Date", isOn: $project.showDateTime)
                    Toggle("Time", isOn: $project.showTime)
                    Toggle("Address", isOn: $project.showAddress)
                    if project.logosFree { Toggle("vs", isOn: $project.freeVersus) }
                } else {
                    Toggle(project.logosAboveActive ? "vs" : "Line", isOn: $project.showSeparator)
                }
            }
            .toggleStyle(.button)

            if project.showLogos && project.template.kind != .player {
                Picker("Logo size", selection: $project.logoSize) {
                    ForEach(LogoSize.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)

                // Each logo on its own (e.g. a bigger home logo)
                let homeScale: Binding<Double> = Binding<Double>(
                    get: { project.logoScale(home: true) },
                    set: { (value: Double) in project.setLogoScale(value, home: true) })
                let awayScale: Binding<Double> = Binding<Double>(
                    get: { project.logoScale(home: false) },
                    set: { (value: Double) in project.setLogoScale(value, home: false) })
                sizeSlider("Home logo", value: homeScale, range: 0.4...1.6)
                sizeSlider("Away logo", value: awayScale, range: 0.4...1.6)

                // Halftime/final in a row: logos beside the scores, or each logo above its score
                if project.template.kind != .gameDay && project.orientation.isHorizontal {
                    Picker("Logo position", selection: $project.logosAbove) {
                        Text("Logos beside").tag(false)
                        Text("Logos above").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            }

            // Optional sponsor logo on top of the post
            HStack {
                Text("Sponsor")
                Spacer()
                Button { pickSponsor() } label: {
                    HStack(spacing: 6) {
                        if let sponsor = project.activeSponsor, let image = LogoStore.shared.image(named: sponsor.fileName) {
                            Image(uiImage: image).resizable().scaledToFit().frame(width: 36, height: 22)
                        }
                        Text(project.activeSponsor?.name ?? "None").lineLimit(1)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2)
                    }
                }
            }
            if project.activeSponsor != nil {
                sizeSlider("Sponsor size", value: $project.sponsorScale, range: 0.08...0.5, reset: 0.22)
            }

            // Halftime/final: an optional second sponsor logo
            if project.template.kind != .gameDay {
                HStack {
                    Text("2nd sponsor")
                    Spacer()
                    Button { pickSponsor2() } label: {
                        HStack(spacing: 6) {
                            if let sponsor = project.activeSponsor2, let image = LogoStore.shared.image(named: sponsor.fileName) {
                                Image(uiImage: image).resizable().scaledToFit().frame(width: 36, height: 22)
                            }
                            Text(project.activeSponsor2?.name ?? "None").lineLimit(1)
                            Image(systemName: "chevron.up.chevron.down").font(.caption2)
                        }
                    }
                }
                if project.activeSponsor2 != nil {
                    sizeSlider("2nd size", value: $project.sponsor2Scale, range: 0.08...0.5, reset: 0.22)
                }
            }

            // Snap to a grid while moving things
            HStack(spacing: 12) {
                Toggle("Snap to grid", isOn: $project.gridOn)
                if project.gridOn {
                    Picker("Grid size", selection: $project.gridStep) {
                        Text("2.5 %").tag(0.025)
                        Text("5 %").tag(0.05)
                        Text("10 %").tag(0.10)
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 190)
                }
            }

            HStack {
                caption("Tap an item to select it, then drag anywhere or use the arrows. Double tap puts it back.")
                Spacer()
                Button("Reset positions", systemImage: "arrow.counterclockwise") {
                    project.resetOffsets()
                }
                .font(.caption)
            }
        }
    }

    // MARK: - Text (color, size, font)

    private enum TextPage: String, CaseIterable, Identifiable {
        case texts = "Texts", scores = "Scores"
        var id: String { rawValue }
    }

    private var textPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Texts (title, date, address) and scores have their own page; Game Day has no scores
            if project.template.kind != .gameDay && project.template.kind != .player {
                HStack(spacing: 12) {
                    Picker("Page", selection: $textPage) {
                        ForEach(TextPage.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    Button("Reset all text settings", systemImage: "arrow.counterclockwise") {
                        project.textSettings = TextStyleSettings()
                    }
                    .labelStyle(.iconOnly)
                }
            }

            if project.template.kind == .player {
                playerTextPage
            } else if project.template.kind == .gameDay || textPage == .texts {
                textsPage
            } else {
                scoresPage
            }
        }
    }

    // MARK: Texts page

    private var textsPage: some View {
        let isGameDay: Bool = project.template.kind == .gameDay
        return VStack(alignment: .leading, spacing: 12) {
            // Shared color and border: every text without its own settings below follows these
            HStack(spacing: 12) {
                Text("All texts").frame(width: 56, alignment: .leading)
                ColorPicker("Color", selection: colorBinding(\.fillHex), supportsOpacity: false).labelsHidden()
                Spacer()
                Text("Border")
                Toggle("Border", isOn: $project.textSettings.outline).labelsHidden()
                ColorPicker("Border color", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                    .labelsHidden()
                    .disabled(!project.textSettings.outline)
            }
            HStack(spacing: 12) {
                Text("Style").frame(width: 56, alignment: .leading)
                Picker("Style", selection: outlinedBinding(\.textOutlined)) {
                    Text("Filled").tag(false)
                    Text("Outlined").tag(true)
                }
                .pickerStyle(.segmented)
            }
            HStack(spacing: 8) {
                Text("Font")
                Spacer(minLength: 8)
                fontMenu(label: fontLabel(project.fontName, same: nil)) {
                    Picker("Font", selection: $project.fontName) {
                        Text("System").tag("")
                        ForEach(fontManager.allFonts) { Text($0.displayName).tag($0.postScriptName) }
                    }
                }
            }

            partSection("Title", key: ItemKey.title, fallback: 1.0, range: 0.3...2.5,
                        sizeBinding: $project.textSettings.textScale, rotatable: true) { EmptyView() }
            if isGameDay {
                partSection("Date", key: ItemKey.date, fallback: 1.0, range: 0.3...2.5,
                            sizeBinding: scaleBinding(\.dateScale)) { EmptyView() }
                partSection("Time", key: ItemKey.time, fallback: 1.0, range: 0.3...2.5,
                            sizeBinding: scaleBinding(\.dateScale)) { EmptyView() }
                partSection("Address", key: ItemKey.address, fallback: 1.0, range: 0.3...2.5,
                            sizeBinding: scaleBinding(\.addressScale)) { EmptyView() }
                partSection("\"vs\"", key: ItemKey.versus, fallback: 1.0, range: 0.3...2.5,
                            sizeBinding: scaleBinding(\.vsScale)) { EmptyView() }
                partSection("Team names", key: ItemKey.names, fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                partSection("Header", key: ItemKey.extra(1), fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                partSection("Subtitle", key: ItemKey.extra(2), fallback: 1.0, range: 0.3...2.5, rotatable: true) { EmptyView() }
                partSection("Extra line", key: ItemKey.extra(3), fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                partSection("Footer", key: ItemKey.extra(4), fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                partSection("Extra line 2", key: ItemKey.extra(5), fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                HStack {
                    Spacer()
                    Button("Reset all text settings", systemImage: "arrow.counterclockwise") {
                        project.textSettings = TextStyleSettings()
                    }
                    .font(.footnote)
                }
            } else if project.logosAboveActive {
                partSection("\"vs\"", key: "versus", fallback: 1.0, range: 0.3...2.5,
                            sizeBinding: scaleBinding(\.vsScale)) { EmptyView() }
            }
        }
    }

    // MARK: Player text settings

    /// Shared color and border, then font, size and outline for every part of the post on its own.
    private var playerTextPage: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Text("All texts").frame(width: 56, alignment: .leading)
                ColorPicker("Color", selection: colorBinding(\.fillHex), supportsOpacity: false).labelsHidden()
                Spacer()
                Text("Border")
                Toggle("Border", isOn: $project.textSettings.outline).labelsHidden()
                ColorPicker("Border color", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                    .labelsHidden()
                    .disabled(!project.textSettings.outline)
            }
            partSection("Title", key: "title", fallback: 1.0, range: 0.3...2.5,
                        sizeBinding: $project.textSettings.textScale, rotatable: true) {
                PlateEditor(project: project, key: ItemKey.playerTitle)
            }
            partSection("First name", key: "first", fallback: project.textSettings.nameScale ?? 1.0, range: 0.3...1.5) { EmptyView() }
            partSection("Last name", key: "last", fallback: project.textSettings.nameScale ?? 1.0, range: 0.3...1.5) { EmptyView() }
            partSection("Number", key: "number", fallback: 1.0, range: 0.3...1.0) {
                sizeSlider("Visibility", value: Binding(
                    get: { project.textSettings.numberOpacity ?? 0.3 },
                    set: { (value: Double) in project.textSettings.numberOpacity = value }), range: 0.05...1.0, reset: 0.3)
            }
            partSection("Stat values", key: "value", fallback: project.textSettings.scoreScale, range: 0.3...1.0) { EmptyView() }
            partSection("Stat labels", key: "label", fallback: project.textSettings.labelScale ?? 1.0, range: 0.3...1.5) { EmptyView() }
            HStack {
                Spacer()
                Button("Reset all text settings", systemImage: "arrow.counterclockwise") {
                    project.textSettings = TextStyleSettings()
                }
                .font(.footnote)
            }
        }
    }

    /// One text of a post: its own size, color, filled/outlined look, border and font (the same controls for every kind of post).
    private func partSection<Extra: View>(_ title: String, key: String, fallback: Double, range: ClosedRange<Double>,
                                          sizeBinding: Binding<Double>? = nil,
                                          rotatable: Bool = false,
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
        let turns: Binding<Int> = Binding<Int>(
            get: { ((project.partLook(key).turns ?? 0) % 4 + 4) % 4 },
            set: { (value: Int) in
                var style: PartStyle = project.partLook(key)
                style.turns = value == 0 ? nil : value
                project.setPartLook(style, key: key)
            })
        return DisclosureGroup(title) {
            VStack(alignment: .leading, spacing: 10) {
                sizeSlider("Size", value: size, range: range)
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
            .padding(.top, 6)
        }
    }

    // MARK: Scores page

    private var scoresPage: some View {
        let boxOn: Bool = project.textSettings.scoreBox == true
        return VStack(alignment: .leading, spacing: 12) {
            sizeSlider("Score size", value: $project.textSettings.scoreScale, range: 0.5...1.0)

            HStack(spacing: 8) {
                Text("Score font")
                Spacer(minLength: 8)
                fontMenu(label: fontLabel(project.scoreFontChoice, same: "Same as title")) {
                    Picker("Score font", selection: $project.scoreFontChoice) {
                        Text("Same as title").tag(String?.none)
                        Text("System").tag(String?.some(""))
                        ForEach(fontManager.allFonts) { Text($0.displayName).tag(String?.some($0.postScriptName)) }
                    }
                }
            }

            Toggle("Colored box behind the scores", isOn: scoreBoxBinding)

            scoreRow("Home", home: true, boxOn: boxOn)
            glowRow("Home", home: true)
            scoreRow("Away", home: false, boxOn: boxOn)
            glowRow("Away", home: false)
            gradientRow("Home", home: true)
            gradientRow("Away", home: false)
            if project.textSettings.homeScoreGradient == true || project.textSettings.awayScoreGradient == true {
                sizeSlider("Gradient", value: glowBinding(\.scoreGradientAmount, default: 0.4), range: 0.1...0.8, reset: 0.4)
            }
            if project.textSettings.homeScoreGlowHex != nil || project.textSettings.awayScoreGlowHex != nil {
                sizeSlider("Glow size", value: glowBinding(\.scoreGlowSize, default: 1.0), range: 0.3...2.0, reset: 1.0)
                sizeSlider("Spread", value: glowBinding(\.scoreGlowSpread, default: 1.0), range: 0.2...2.0, reset: 1.0)
                sizeSlider("Strength", value: glowBinding(\.scoreGlowOpacity, default: 0.6), range: 0.1...1.0, reset: 0.6)
            }

            // Dark edge around filled digits (shared with the texts)
            if !boxOn {
                HStack(spacing: 12) {
                    Text("Border").frame(width: 56, alignment: .leading)
                    Toggle("Border", isOn: $project.textSettings.outline).labelsHidden()
                    ColorPicker("Border color", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                        .labelsHidden()
                        .disabled(!project.textSettings.outline)
                    Spacer()
                }
            }
        }
    }

    /// Gradient in the digits of one score (lighter at the top, darker at the bottom, around the digit color).
    private func gradientRow(_ title: String, home: Bool) -> some View {
        let on: Binding<Bool> = outlinedBinding(home ? \.homeScoreGradient : \.awayScoreGradient)
        return HStack(spacing: 12) {
            Text("\(title) gradient").frame(width: 110, alignment: .leading)
            Toggle("\(title) gradient", isOn: on).labelsHidden()
            Spacer()
        }
    }

    /// Glow of one score: on/off and its color (default orange-red).
    private func glowRow(_ title: String, home: Bool) -> some View {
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

    private func glowBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Double?>, default fallback: Double) -> Binding<Double> {
        Binding<Double>(
            get: { project.textSettings[keyPath: keyPath] ?? fallback },
            set: { (value: Double) in
                var settings: TextStyleSettings = project.textSettings
                settings[keyPath: keyPath] = value
                project.textSettings = settings
            })
    }

    /// One score: filled or outlined, the digit color and, with a box, the box color.
    private func scoreRow(_ title: String, home: Bool, boxOn: Bool) -> some View {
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

    // MARK: - Output

    private var outputPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Show safe zone (dimmed, red lines, items snap to it)", isOn: $showSafeZone)
            Toggle("Export as JPEG (otherwise PNG)", isOn: $exportAsJPEG)
            caption("Save the image with the Save button. It is stored in your photo library.")
        }
    }

    // MARK: - Helpers

    /// Display name of a font choice; nil means "same as" the other font.
    private func fontLabel(_ name: String?, same: String?) -> String {
        guard let name else { return same ?? "System" }
        if name.isEmpty { return "System" }
        return fontManager.allFonts.first { $0.postScriptName == name }?.displayName ?? name
    }

    /// A font menu whose label stays on one line; a long font name is shortened in the middle.
    private func fontMenu<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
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

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }

    private func colorBinding(_ keyPath: WritableKeyPath<TextStyleSettings, String>) -> Binding<Color> {
        Binding(get: { Color(hex: project.textSettings[keyPath: keyPath]) },
                set: { project.textSettings[keyPath: keyPath] = $0.hexString })
    }

    /// An on/off switch stored as an optional flag in the text style (nil = off).
    private func outlinedBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Bool?>) -> Binding<Bool> {
        Binding(get: { project.textSettings[keyPath: keyPath] == true },
                set: { on in
                    var settings: TextStyleSettings = project.textSettings
                    settings[keyPath: keyPath] = on
                    project.textSettings = settings
                })
    }

    /// Digit color of one score; falls back to the shared score color.
    private func ownScoreColorBinding(home: Bool) -> Binding<Color> {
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
    private func ownScoreBoxBinding(home: Bool) -> Binding<Color> {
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
    private var scoreBoxBinding: Binding<Bool> {
        Binding(get: { project.textSettings.scoreBox == true },
                set: { on in
                    var settings = project.textSettings
                    settings.scoreBox = on
                    if on, settings.scoreFillHex == nil { settings.scoreFillHex = "#000000" }
                    project.textSettings = settings
                })
    }

    /// A size stored as an optional (nil = 100 %).
    private func scaleBinding(_ keyPath: WritableKeyPath<TextStyleSettings, Double?>) -> Binding<Double> {
        Binding<Double>(
            get: { project.textSettings[keyPath: keyPath] ?? 1.0 },
            set: { (newValue: Double) in project.textSettings[keyPath: keyPath] = newValue }
        )
    }

    /// Slider row with a label and the value in percent. A double tap puts it back to `reset`.
    private func sizeSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>, reset: Double = 1.0) -> some View {
        HStack {
            Text(title).frame(width: 90, alignment: .leading)
            Slider(value: value, in: range)
            Text("\(Int((value.wrappedValue * 100).rounded())) %")
                .font(.caption.monospacedDigit())
                .frame(width: 48, alignment: .trailing)
        }
        .resetOnDoubleTap(value, to: reset)
    }

    private func teamButton(_ side: TeamSide, _ team: TeamRef?) -> some View {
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

    private func scoreField(_ label: String, value: Binding<Int>) -> some View {
        VStack(spacing: 4) {
            Text(label).font(.caption).lineLimit(1)
            HStack(spacing: 6) {
                TextField("0", value: value, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 64)
                    .focused($focused)
                Stepper("", value: value, in: 0...199).labelsHidden()
            }
        }
    }
}
