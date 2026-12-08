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
    case photo, match, layout, text, output

    var id: String { rawValue }

    var title: String {
        switch self {
            case .photo  : return "Photo"
            case .match  : return "Match"
            case .layout : return "Layout"
            case .text   : return "Text"
            case .output : return "Output"
        }
    }

    var icon: String {
        switch self {
            case .photo  : return "photo"
            case .match  : return "sportscourt"
            case .layout : return "rectangle.3.group"
            case .text   : return "textformat"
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

    @State private var tool: EditorTool = .photo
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
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                panel
                    .padding(.horizontal)
                    .padding(.vertical, 12)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .frame(height: 220)

            Divider()
            toolBar
        }
        .onAppear { project.movingTexts = tool == .layout }
        .onChange(of: tool) { _, newTool in
            focused = false
            project.movingTexts = newTool == .layout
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

    private var toolBar: some View {
        HStack(spacing: 0) {
            ForEach(EditorTool.allCases) { item in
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

            caption("Drag the preview to move the photo, pinch to zoom, double-tap to reset.")

            if project.template.kind == .gameDay {
                caption(project.homeTeam == nil
                        ? "Choose the home team (Match) to save this photo for it."
                        : "The photo is saved for \(project.homeTeam!.name) and used automatically next time.")
            }
        }
    }

    // MARK: - Match (teams, scores or game day details)

    private var matchPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                teamButton(.home, project.homeTeam)
                teamButton(.away, project.awayTeam)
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

            if project.template.kind == .gameDay {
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

            if project.template.kind == .gameDay {
                Picker("Logos", selection: $project.logosVertical) {
                    Text("Side by side").tag(false)
                    Text("Stacked").tag(true)
                }
                .pickerStyle(.segmented)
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
                Toggle("Logos", isOn: $project.showLogos)
                Toggle("Title", isOn: $project.showTitle)
                if project.template.kind == .gameDay {
                    Toggle("Date & time", isOn: $project.showDateTime)
                    Toggle("Address", isOn: $project.showAddress)
                } else {
                    Toggle("Line", isOn: $project.showSeparator)
                }
            }
            .toggleStyle(.button)

            if project.showLogos {
                Picker("Logo size", selection: $project.logoSize) {
                    ForEach(LogoSize.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
            }

            HStack {
                caption("Drag texts and logos in the preview to move them.")
                Spacer()
                Button("Reset positions", systemImage: "arrow.counterclockwise") {
                    project.resetOffsets()
                }
                .font(.caption)
            }
        }
    }

    // MARK: - Text (color, size, font)

    private var textPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                ColorPicker("Text", selection: colorBinding(\.fillHex), supportsOpacity: false)
                ColorPicker("Outline", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                    .disabled(!project.textSettings.outline)
                Toggle("Outline", isOn: $project.textSettings.outline)
                    .toggleStyle(.button)
            }

            if project.template.kind != .gameDay {
                sizeSlider("Score size", value: $project.textSettings.scoreScale, range: 0.5...1.0)
            }
            sizeSlider(project.template.kind == .gameDay ? "Text size" : "Title size",
                       value: $project.textSettings.textScale, range: 0.5...1.5)

            HStack {
                Text(project.template.kind == .gameDay ? "Font" : "Title font")
                Spacer()
                Picker("Font", selection: $project.fontName) {
                    Text("System").tag("")
                    ForEach(fontManager.allFonts) { Text($0.displayName).tag($0.postScriptName) }
                }
                .pickerStyle(.menu)
                Button("Reset", systemImage: "arrow.counterclockwise") {
                    project.textSettings = TextStyleSettings()
                }
                .labelStyle(.iconOnly)
            }

            if project.template.kind != .gameDay {
                HStack {
                    Text("Score font")
                    Spacer()
                    Picker("Score font", selection: $project.scoreFontChoice) {
                        Text("Same as title").tag(String?.none)
                        Text("System").tag(String?.some(""))
                        ForEach(fontManager.allFonts) { Text($0.displayName).tag(String?.some($0.postScriptName)) }
                    }
                    .pickerStyle(.menu)
                }
            }
        }
    }

    // MARK: - Output

    private var outputPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Show profile-grid safe zone", isOn: $showSafeZone)
            Toggle("Export as JPEG (otherwise PNG)", isOn: $exportAsJPEG)
            caption("Save the image with the button at the top right. It is stored in your photo library.")
        }
    }

    // MARK: - Helpers

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }

    private func colorBinding(_ keyPath: WritableKeyPath<TextStyleSettings, String>) -> Binding<Color> {
        Binding(get: { Color(hex: project.textSettings[keyPath: keyPath]) },
                set: { project.textSettings[keyPath: keyPath] = $0.hexString })
    }

    private func sizeSlider(_ title: String, value: Binding<Double>, range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title).frame(width: 90, alignment: .leading)
            Slider(value: value, in: range)
            Text("\(Int((value.wrappedValue * 100).rounded())) %")
                .font(.caption.monospacedDigit())
                .frame(width: 48, alignment: .trailing)
        }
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
