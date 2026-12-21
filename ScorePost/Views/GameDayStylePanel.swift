//
//  GameDayStylePanel.swift
//  ScorePost
//
//  The "Design" tab of the Game Day post: free text lines, team names, separator, date and time format,
//  and a style for each text (plate, spacing, icon, lines, shadow, colors). Everything is saved per home team.
//

import SwiftUI


struct GameDayStylePanel: View {
    @Bindable var project : EditorProject
    @FocusState.Binding var focused : Bool

    @State private var selectedKey: String = ItemKey.title

    private struct IconChoice: Identifiable {
        let name   : String
        let symbol : String
        var id: String { symbol }
    }

    private let icons: [IconChoice] = [IconChoice(name: "None", symbol: ""), IconChoice(name: "Calendar", symbol: "calendar"),
                                       IconChoice(name: "Clock", symbol: "clock"),
                                       IconChoice(name: "Pin", symbol: "mappin.and.ellipse"),
                                       IconChoice(name: "Ball", symbol: "basketball.fill")]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            startLooks
            Divider()
            textLines
            Divider()
            teamsAndSeparator
            Divider()
            dateAndTime
            Divider()
            itemEditor
            Divider()
            Button("Back to plain design", systemImage: "arrow.counterclockwise", role: .destructive) {
                project.resetDesign()
            }
            .font(.callout)
        }
    }

    // MARK: - Starter looks

    private var startLooks: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Starter looks").font(.headline)
            HStack(spacing: 8) {
                ForEach(StarterLook.allCases) { (look: StarterLook) in
                    Button { project.applyStarterLook(look) } label: {
                        VStack(spacing: 2) {
                            Text(look.title).font(.callout.weight(.semibold))
                            Text(look.detail).font(.caption2).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(6)
                        .background(Color.secondary.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            }
            caption("A starter look only sets the options below (and uses the color of the home logo). You can change everything afterwards.")
        }
    }

    // MARK: - Free text lines

    private var textLines: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Extra text lines").font(.headline)
            ForEach(0..<4, id: \.self) { (index: Int) in
                HStack(spacing: 8) {
                    Toggle("", isOn: onBinding(index)).labelsHidden()
                    TextField(extraPlaceholder(index), text: extraBinding(index))
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .focused($focused)
                }
            }
            caption("Header, subtitle, extra line and footer. Empty lines are not shown. Move them in the Layout tab.")
        }
    }

    private func extraPlaceholder(_ index: Int) -> String {
        switch index {
            case 0  : return "Header (top)"
            case 1  : return "Subtitle (under the title)"
            case 2  : return "Extra line (under the address)"
            default : return "Footer (bottom)"
        }
    }

    private func extraBinding(_ index: Int) -> Binding<String> {
        Binding(get: { project.extraTexts[index] },
                set: { (value: String) in
                    var list: [String] = project.extraTexts
                    list[index] = value
                    project.extraTexts = list
                })
    }

    private func onBinding(_ index: Int) -> Binding<Bool> {
        Binding(get: { project.extraOn[index] },
                set: { (value: Bool) in
                    var list: [Bool] = project.extraOn
                    list[index] = value
                    project.extraOn = list
                })
    }

    // MARK: - Names and separator

    private var teamsAndSeparator: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Teams").font(.headline)
            Picker("Team names", selection: Binding(get: { project.namesMode }, set: { (value: NameMode) in project.namesMode = value })) {
                ForEach(NameMode.allCases) { (mode: NameMode) in Text(mode.title).tag(mode) }
            }
            .pickerStyle(.segmented)
            caption("Team names next to the logos (only when the logos are side by side).")

            Picker("Separator", selection: Binding(get: { project.versusMode }, set: { (value: VersusMode) in project.versusMode = value })) {
                ForEach(VersusMode.allCases) { (mode: VersusMode) in Text(mode.title).tag(mode) }
            }
            .pickerStyle(.segmented)
            if project.versusMode == .custom {
                TextField("Own separator", text: Binding(get: { project.versusCustom }, set: { (value: String) in project.versusCustom = value }))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
            }
        }
    }

    // MARK: - Date and time

    private var dateAndTime: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Date and time").font(.headline)
            HStack {
                Text("Date")
                Spacer()
                Picker("Date", selection: dateStyleBinding) {
                    ForEach(PostDateStyle.allCases) { (style: PostDateStyle) in Text(style.title).tag(style) }
                }
                .labelsHidden()
            }
            HStack {
                Text("Time")
                Spacer()
                Picker("Time", selection: timeStyleBinding) {
                    ForEach(PostTimeStyle.allCases) { (style: PostTimeStyle) in Text(style.title).tag(style) }
                }
                .labelsHidden()
            }
            TextField("Own date text (e.g. TONIGHT)", text: Binding(get: { project.dateText }, set: { (value: String) in project.dateText = value }))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            TextField("Own time text (e.g. TIP-OFF 7 PM)", text: Binding(get: { project.timeText }, set: { (value: String) in project.timeText = value }))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            caption("Own texts replace the formatted date or time.")
        }
    }

    private var dateStyleBinding: Binding<PostDateStyle> {
        Binding(get: { PostDateStyle(rawValue: project.textSettings.dateStyle ?? "") ?? .numeric },
                set: { (value: PostDateStyle) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.dateStyle = value.rawValue
                    project.textSettings = settings
                })
    }

    private var timeStyleBinding: Binding<PostTimeStyle> {
        Binding(get: { PostTimeStyle(rawValue: project.textSettings.timeStyle ?? "") ?? .h24 },
                set: { (value: PostTimeStyle) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.timeStyle = value.rawValue
                    project.textSettings = settings
                })
    }

    // MARK: - Style of one text

    private var keys: [String] {
        [ItemKey.title, ItemKey.date, ItemKey.time, ItemKey.address, ItemKey.versus, ItemKey.names,
         ItemKey.extra(1), ItemKey.extra(2), ItemKey.extra(3), ItemKey.extra(4)]
    }

    private var itemEditor: some View {
        let key: String = selectedKey
        return VStack(alignment: .leading, spacing: 8) {
            Text("Text style").font(.headline)
            Picker("Text", selection: $selectedKey) {
                ForEach(keys, id: \.self) { (k: String) in Text(ItemKey.label(k)).tag(k) }
            }
            .pickerStyle(.menu)

            HStack {
                ColorPicker("Text color", selection: colorBinding(key, \.fillHex, fallback: project.textSettings.fillHex))
                Button("Reset") { update(key) { (item: inout ItemStyle) in item.fillHex = nil } }
                    .font(.caption)
            }
            Toggle("Capitals", isOn: flag(key, \.uppercase))
            Toggle("Shadow", isOn: flag(key, \.shadow))
            Toggle("Lines left and right", isOn: flag(key, \.rules))

            HStack {
                Text("Size")
                Slider(value: number(key, \.scale, default: 1.0), in: 0.5...1.6)
            }
            HStack {
                Text("Spacing")
                Slider(value: number(key, \.tracking, default: 0.0), in: 0...0.3)
            }

            Picker("Icon", selection: iconBinding(key)) {
                ForEach(icons) { (entry: IconChoice) in Text(entry.name).tag(entry.symbol) }
            }
            .pickerStyle(.segmented)

            plateEditor(key)

            if key == ItemKey.title {
                titleColors
            }
        }
    }

    private func plateEditor(_ key: String) -> some View {
        let hasPlate: Bool = project.itemStyle(key).plateHex != nil
        return VStack(alignment: .leading, spacing: 8) {
            Toggle("Plate behind the text", isOn: Binding(
                get: { hasPlate },
                set: { (on: Bool) in
                    update(key) { (item: inout ItemStyle) in
                        item.plateHex = on ? (project.homeLogoColorHex() ?? "#F26B21") : nil
                    }
                }))
            if hasPlate {
                HStack {
                    ColorPicker("Plate color", selection: colorBinding(key, \.plateHex, fallback: "#F26B21"))
                    Button("From logo") {
                        if let hex = project.homeLogoColorHex() { update(key) { (item: inout ItemStyle) in item.plateHex = hex } }
                    }
                    .font(.caption)
                    .disabled(project.homeLogoColorHex() == nil)
                }
                Toggle("Border", isOn: Binding(
                    get: { project.itemStyle(key).plateBorderHex != nil },
                    set: { (on: Bool) in update(key) { (item: inout ItemStyle) in item.plateBorderHex = on ? "#FFFFFF" : nil } }))
                if project.itemStyle(key).plateBorderHex != nil {
                    ColorPicker("Border color", selection: colorBinding(key, \.plateBorderHex, fallback: "#FFFFFF"))
                }
                HStack {
                    Text("Opacity")
                    Slider(value: number(key, \.plateOpacity, default: 1.0), in: 0.2...1.0)
                }
                HStack {
                    Text("Slant")
                    Slider(value: number(key, \.skew, default: 0.0), in: 0...0.5)
                }
                Toggle("Rounded ends", isOn: flag(key, \.pill))
                Toggle("Full width", isOn: flag(key, \.plateWide))
            }
        }
    }

    private var titleColors: some View {
        let key: String = ItemKey.title
        return VStack(alignment: .leading, spacing: 8) {
            Toggle("Last word in another color", isOn: Binding(
                get: { project.itemStyle(key).fill2Hex != nil },
                set: { (on: Bool) in
                    update(key) { (item: inout ItemStyle) in
                        item.fill2Hex = on ? (project.homeLogoColorHex() ?? "#FFC800") : nil
                        if !on { item.outline2 = nil }
                    }
                }))
            if project.itemStyle(key).fill2Hex != nil {
                HStack {
                    ColorPicker("Color of the last word", selection: colorBinding(key, \.fill2Hex, fallback: "#FFC800"))
                    Button("From logo") {
                        if let hex = project.homeLogoColorHex() { update(key) { (item: inout ItemStyle) in item.fill2Hex = hex } }
                    }
                    .font(.caption)
                    .disabled(project.homeLogoColorHex() == nil)
                }
                Toggle("Last word as outline", isOn: flag(key, \.outline2))
            }
            caption("The title needs at least two words.")
        }
    }

    // MARK: - Bindings into the item style

    private func update(_ key: String, _ change: (inout ItemStyle) -> Void) {
        var item: ItemStyle = project.itemStyle(key)
        change(&item)
        project.setItemStyle(item, key: key)
    }

    private func flag(_ key: String, _ keyPath: WritableKeyPath<ItemStyle, Bool?>) -> Binding<Bool> {
        Binding(get: { project.itemStyle(key)[keyPath: keyPath] == true },
                set: { (on: Bool) in update(key) { (item: inout ItemStyle) in item[keyPath: keyPath] = on ? true : nil } })
    }

    private func number(_ key: String, _ keyPath: WritableKeyPath<ItemStyle, Double?>, default fallback: Double) -> Binding<Double> {
        Binding(get: { project.itemStyle(key)[keyPath: keyPath] ?? fallback },
                set: { (value: Double) in update(key) { (item: inout ItemStyle) in item[keyPath: keyPath] = abs(value - fallback) < 0.001 ? nil : value } })
    }

    private func colorBinding(_ key: String, _ keyPath: WritableKeyPath<ItemStyle, String?>, fallback: String) -> Binding<Color> {
        Binding(get: { Color(hex: project.itemStyle(key)[keyPath: keyPath] ?? fallback) },
                set: { (color: Color) in update(key) { (item: inout ItemStyle) in item[keyPath: keyPath] = color.hexString } })
    }

    private func iconBinding(_ key: String) -> Binding<String> {
        Binding(get: { project.itemStyle(key).icon ?? "" },
                set: { (symbol: String) in update(key) { (item: inout ItemStyle) in item.icon = symbol.isEmpty ? nil : symbol } })
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }
}
