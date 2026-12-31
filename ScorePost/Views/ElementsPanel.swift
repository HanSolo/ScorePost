//
//  ElementsPanel.swift
//  ScorePost
//
//  The "Elements" tab. Tap an element in the preview (or choose it in the bar above the panel) and this tab shows
//  everything about that one element, always in the same order: its text, then size, rotation, color,
//  filled/outlined, border and font, then the effects that belong to it. Nothing selected: the settings that are
//  shared by all texts.
//

import SwiftUI


extension ControlsPanel {

    var elementsPanel: some View {
        VStack(alignment: .leading, spacing: 14) {
            if project.selectionSet.count > 1 {
                selectionTools
            }
            if project.selectionSet.count > 1 && !project.multiSelection.isEmpty {
                // Several items picked one by one: only the arrange tools (their texts are edited one at a time)
                EmptyView()
            } else if let target = project.selectedTarget, project.selectedItem != nil {
                HStack {
                    Text(target.label).font(.title3.weight(.semibold))
                    Spacer()
                    Button("All texts") { project.selectedTarget = nil }
                        .font(.callout)
                }
                inspector(for: target)
            } else {
                allTexts
            }
            KitSection("Position", key: "elements.position", open: false) { positionSection }
        }
    }

    // MARK: Several items selected

    /// Align, distribute, group and reset for the selected items (picked together or one group).
    var selectionTools: some View {
        let set: Set<MoveTarget> = project.selectionSet
        let names: String = set.sorted { (a: MoveTarget, b: MoveTarget) -> Bool in a.rawValue < b.rawValue }
            .map { (t: MoveTarget) -> String in t.label }
            .joined(separator: ", ")
        let isGroup: Bool = project.selectionIsGroup
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(isGroup ? "Group of \(set.count)" : "\(set.count) selected").font(.title3.weight(.semibold))
                Spacer()
                Button("Clear") { project.selectedTarget = nil }.font(.callout)
            }
            Text(names).font(.caption).foregroundStyle(.secondary)

            Text("Align").font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                alignButton("align.horizontal.left", "Align left", .left)
                alignButton("align.horizontal.center", "Center horizontally", .centerX)
                alignButton("align.horizontal.right", "Align right", .right)
                alignButton("align.vertical.top", "Align top", .top)
                alignButton("align.vertical.center", "Center vertically", .centerY)
                alignButton("align.vertical.bottom", "Align bottom", .bottom)
            }

            Text("Distribute").font(.subheadline.weight(.semibold))
            HStack(spacing: 8) {
                Button { project.distribute(horizontally: true) } label: {
                    Label("Horizontally", systemImage: "distribute.horizontal.center").frame(maxWidth: .infinity)
                }
                Button { project.distribute(horizontally: false) } label: {
                    Label("Vertically", systemImage: "distribute.vertical.center").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
            .disabled(set.count < 3)

            HStack(spacing: 8) {
                if isGroup {
                    Button { project.ungroupSelection() } label: {
                        Label("Ungroup", systemImage: "rectangle.3.group").frame(maxWidth: .infinity)
                    }
                } else {
                    Button { project.groupSelection() } label: {
                        Label("Group", systemImage: "rectangle.3.group.fill").frame(maxWidth: .infinity)
                    }
                }
                Button { project.resetSelectedOffsets() } label: {
                    Label("Reset positions", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)

            InfoNote(text: "Tap the check mark button next to the item names to pick several items, one after the other. Drag in the preview or use the arrows to move them together. A group is selected and moved as one: tap any item of it. Align uses the outer edges of the selection; distribute keeps the first and the last item and spaces the rest evenly.")
            Divider()
        }
    }

    func alignButton(_ symbol: String, _ label: String, _ edge: AlignEdge) -> some View {
        Button { project.align(edge) } label: {
            Image(systemName: symbol)
                .font(.body)
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.bordered)
        .accessibilityLabel(label)
    }

    // MARK: Nothing selected: shared settings

    var allTexts: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("All texts").font(.title3.weight(.semibold))
            Text("Tap an element in the preview, or choose it in the bar above the panel, to change it on its own. What you set here is used by every text that has no settings of its own.")
                .font(.callout)
                .foregroundStyle(.secondary)

            KitRow("Color") {
                ColorPicker("Color", selection: colorBinding(\.fillHex), supportsOpacity: false).labelsHidden()
            }
            Picker("Style", selection: outlinedBinding(\.textOutlined)) {
                Text("Filled").tag(false)
                Text("Outlined").tag(true)
            }
            .pickerStyle(.segmented)
            KitRow("Border") {
                ColorPicker("Border color", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                    .labelsHidden()
                    .disabled(!project.textSettings.outline)
                Toggle("Border", isOn: $project.textSettings.outline).labelsHidden()
            }
            if project.textSettings.outline || project.textSettings.textOutlined == true {
                sizeSlider("Border and line width", value: sharedBorderWidth, range: 0.2...2.0, reset: 1.0)
            }
            KitRow("Font") {
                fontMenu(label: fontLabel(project.fontName, same: nil)) {
                    Picker("Font", selection: $project.fontName) {
                        Text("System").tag("")
                        ForEach(fontManager.allFonts) { Text($0.displayName).tag($0.postScriptName) }
                    }
                }
            }
            HStack {
                Spacer()
                Button("Reset all text settings", systemImage: "arrow.counterclockwise") {
                    project.textSettings = TextStyleSettings()
                }
                .font(.footnote)
            }
        }
    }

    // MARK: Position (grid, reset)

    var positionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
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
                caption("Tap an item to select it, then drag anywhere or use the arrows. A double tap puts it back.")
                Spacer()
                Button("Reset positions", systemImage: "arrow.counterclockwise") {
                    project.resetOffsets()
                }
                .font(.caption)
            }
        }
    }

    // MARK: Inspector

    @ViewBuilder
    func inspector(for target: MoveTarget) -> some View {
        switch target {
            case .title                              : titleInspector
            case .dateTime                           : dateInspector
            case .time                               : timeInspector
            case .address                            : addressInspector
            case .text1, .text2, .text3, .text4, .text5 : lineInspector(target)
            case .homeScore                          : scoreInspector(home: true)
            case .awayScore                          : scoreInspector(home: false)
            case .logoGroup                          : logoInspector(home: true, away: true)
            case .homeLogo                           : logoInspector(home: true, away: false)
            case .awayLogo                           : logoInspector(home: false, away: true)
            case .sponsor                            : sponsorInspector(second: false)
            case .sponsor2                           : sponsorInspector(second: true)
            case .divider                            : dividerInspector
            case .firstName                          : nameInspector(key: "first")
            case .lastName                           : nameInspector(key: "last")
            case .number                             : numberInspector
            case .stat1, .stat2, .stat3, .stat4, .stat5, .stat6 : statInspector
        }
    }

    // MARK: Title

    var titleInspector: some View {
        let kind: TemplateKind = project.template.kind
        return VStack(alignment: .leading, spacing: 12) {
            TextField("Title", text: $project.title)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            // The percentage is relative to the same title of a halftime post, so 100 % is the same size everywhere
            let unit: Double = project.titleSizeUnit
            let titleSize: Binding<Double> = Binding<Double>(
                get: { project.textSettings.textScale * unit },
                set: { (value: Double) in project.textSettings.textScale = value / unit })
            partControls(key: ItemKey.title, fallback: 1.0, range: 0.3...4.0,
                         sizeBinding: titleSize, rotatable: true, reset: unit) { EmptyView() }
            if kind == .gameDay {
                ItemEffectsEditor(project: project, key: ItemKey.title)
            } else if kind == .player {
                PlateEditor(project: project, key: ItemKey.playerTitle)
            }
        }
    }

    // MARK: Game Day: date, time, address, free lines

    var dateInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("Date & time", selection: $project.date)
            partControls(key: ItemKey.date, fallback: 1.0, range: 0.3...2.5,
                         sizeBinding: scaleBinding(\.dateScale)) { EmptyView() }
            DateFormatEditor(project: project, isDate: true, focused: $focused)
            ItemEffectsEditor(project: project, key: ItemKey.date)
        }
    }

    var timeInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("Date & time", selection: $project.date)
            partControls(key: ItemKey.time, fallback: 1.0, range: 0.3...2.5,
                         sizeBinding: scaleBinding(\.dateScale)) { EmptyView() }
            DateFormatEditor(project: project, isDate: false, focused: $focused)
            ItemEffectsEditor(project: project, key: ItemKey.time)
        }
    }

    var addressInspector: some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Address", text: $project.address, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
                .onChange(of: project.address) { _, _ in project.saveAddress() }
            partControls(key: ItemKey.address, fallback: 1.0, range: 0.3...2.5,
                         sizeBinding: scaleBinding(\.addressScale)) { EmptyView() }
            ItemEffectsEditor(project: project, key: ItemKey.address)
        }
    }

    func lineInspector(_ target: MoveTarget) -> some View {
        let index: Int
        switch target {
            case .text1 : index = 0
            case .text2 : index = 1
            case .text3 : index = 2
            case .text4 : index = 3
            default     : index = 4
        }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Toggle("", isOn: lineOn(index)).labelsHidden()
                TextField(linePlaceholder(index), text: lineText(index))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
            }
            partControls(key: ItemKey.extra(index + 1), fallback: 1.0, range: 0.3...2.5, rotatable: index == 1) { EmptyView() }
            ItemEffectsEditor(project: project, key: ItemKey.extra(index + 1))
        }
    }

    // MARK: Scores

    func scoreInspector(home: Bool) -> some View {
        let boxOn: Bool = project.textSettings.scoreBox == true
        let title: String = home ? "Home" : "Away"
        let key: String = home ? ItemKey.homeScore : ItemKey.awayScore
        return VStack(alignment: .leading, spacing: 12) {
            scoreRow(title, home: home, boxOn: boxOn)
            KitSection("Layout", key: "element.layout", open: false) {
                partEffects(key: key, text: false, section: .layout)
            }
            KitSection("Glow and gradient", key: "element.effects", open: false) {
                partEffects(key: key, text: false, gradient: true, section: .effects)
            }

            sizeSlider("Score size (both)", value: $project.textSettings.scoreScale, range: 0.2...1.0)
            KitSection("Font, box and border (both)", key: "element.scoreshared", open: false) {
                KitRow("Font") {
                    fontMenu(label: fontLabel(project.scoreFontChoice, same: "Same as title")) {
                        Picker("Score font", selection: $project.scoreFontChoice) {
                            Text("Same as title").tag(String?.none)
                            Text("System").tag(String?.some(""))
                            ForEach(fontManager.allFonts) { Text($0.displayName).tag(String?.some($0.postScriptName)) }
                        }
                    }
                }
                KitRow("Colored box behind the scores") {
                    Toggle("Colored box behind the scores", isOn: scoreBoxBinding).labelsHidden()
                }
                if !boxOn {
                    KitRow("Border") {
                        ColorPicker("Border color", selection: colorBinding(\.strokeHex), supportsOpacity: false)
                            .labelsHidden()
                            .disabled(!project.textSettings.outline)
                        Toggle("Border", isOn: $project.textSettings.outline).labelsHidden()
                    }
                }
                if !boxOn, project.textSettings.outline || project.partLook(ItemKey.homeScore).outlined == true
                    || project.partLook(ItemKey.awayScore).outlined == true {
                    sizeSlider("Border and line width", value: sharedBorderWidth, range: 0.2...2.0, reset: 1.0)
                }
            }
            InfoNote(text: "Both scores always have the same size: the size at which the longer score fits. Size, font, box on/off and border are shared; color, filled/outlined, tilt, glow and gradient are for each score.")
        }
    }

    // MARK: Logos and sponsors

    func logoInspector(home: Bool, away: Bool) -> some View {
        let kind: TemplateKind = project.template.kind
        return VStack(alignment: .leading, spacing: 12) {
            Picker("Logo size", selection: $project.logoSize) {
                ForEach(LogoSize.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            logoScaleSliders(home: home, away: away)
            KitSection("Border, tilt and glow", key: "element.tiltglow", open: false) {
                if home {
                    if away { Text("Home logo").font(.subheadline.weight(.semibold)) }
                    partEffects(key: ItemKey.homeLogo, text: false, section: .layout)
                    partEffects(key: ItemKey.homeLogo, text: false, section: .effects)
                }
                if away {
                    if home { Divider() }
                    if home { Text("Away logo").font(.subheadline.weight(.semibold)) }
                    partEffects(key: ItemKey.awayLogo, text: false, section: .layout)
                    partEffects(key: ItemKey.awayLogo, text: false, section: .effects)
                }
            }
            if kind == .gameDay && project.namesMode != .off {
                Divider()
                Text("Team names").font(.subheadline.weight(.semibold))
                partControls(key: ItemKey.names, fallback: 1.0, range: 0.3...2.5) { EmptyView() }
                ItemEffectsEditor(project: project, key: ItemKey.names)
            }
        }
    }

    func sponsorInspector(second: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if second {
                sponsorRow("2nd sponsor", sponsor: project.activeSponsor2, pick: pickSponsor2)
                sizeSlider("Size", value: $project.sponsor2Scale, range: 0.08...0.5, reset: 0.22)
                KitSection("Border, tilt and glow", key: "element.tiltglow", open: false) {
                    partEffects(key: ItemKey.sponsor2, text: false, section: .layout)
                    partEffects(key: ItemKey.sponsor2, text: false, section: .effects)
                }
            } else {
                sponsorRow("Sponsor", sponsor: project.activeSponsor, pick: pickSponsor)
                sizeSlider("Size", value: $project.sponsorScale, range: 0.08...0.5, reset: 0.22)
                KitSection("Border, tilt and glow", key: "element.tiltglow", open: false) {
                    partEffects(key: ItemKey.sponsor, text: false, section: .layout)
                    partEffects(key: ItemKey.sponsor, text: false, section: .effects)
                }
            }
        }
    }

    // MARK: Line / "vs"

    var dividerInspector: some View {
        let kind: TemplateKind = project.template.kind
        return VStack(alignment: .leading, spacing: 12) {
            if kind == .gameDay {
                partControls(key: ItemKey.versus, fallback: 1.0, range: 0.3...2.5,
                             sizeBinding: scaleBinding(\.vsScale)) { EmptyView() }
                ItemEffectsEditor(project: project, key: ItemKey.versus)
            } else {
                KitRow(project.logosAboveActive ? "Show \"vs\"" : "Show the line") {
                    Toggle("Show", isOn: $project.showSeparator).labelsHidden()
                }
                if project.logosAboveActive {
                    partControls(key: "versus", fallback: 1.0, range: 0.3...2.5,
                                 sizeBinding: scaleBinding(\.vsScale)) { EmptyView() }
                }
            }
        }
    }

    // MARK: Player of the match

    func nameInspector(key: String) -> some View {
        // The first name is shown smaller by default; the same percentage on both gives the same size
        let base: Double = project.textSettings.nameScale ?? 1.0
        let fallback: Double = key == "first" ? base * SampleTemplates.firstNameRatio : base
        return partControls(key: key, fallback: fallback, range: 0.3...1.5, reset: fallback) { EmptyView() }
    }

    var numberInspector: some View {
        partControls(key: "number", fallback: 1.0, range: 0.3...3.0) {
            sizeSlider("Visibility", value: Binding(
                get: { project.textSettings.numberOpacity ?? 0.3 },
                set: { (value: Double) in project.textSettings.numberOpacity = value }), range: 0.05...1.0, reset: 0.3)
        }
    }

    var statInspector: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Values").font(.subheadline.weight(.semibold))
            partControls(key: "value", fallback: project.textSettings.scoreScale, range: 0.3...1.0) { EmptyView() }
            Divider()
            Text("Labels").font(.subheadline.weight(.semibold))
            partControls(key: "label", fallback: project.textSettings.labelScale ?? 1.0, range: 0.3...1.5) { EmptyView() }
            InfoNote(text: "All statistics have the same size and look: the values on top, the labels below.")
        }
    }
}
