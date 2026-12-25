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

    @State private var showIconPicker: Bool = false

    @AppStorage("ScorePost.design.open.starter") private var openStarter: Bool = true
    @AppStorage("ScorePost.design.open.texts")   private var openTexts  : Bool = false
    @AppStorage("ScorePost.design.open.date")    private var openDate   : Bool = false
    @AppStorage("ScorePost.design.open.style")   private var openStyle  : Bool = true

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            caption("Tap a text in the preview to style it, drag it to move it.")
            section("Starter looks", $openStarter) { startLooks }
            section("Texts and teams", $openTexts) {
                VStack(alignment: .leading, spacing: 14) {
                    textLines
                    teamsAndSeparator
                }
            }
            section("Date and time", $openDate) { dateAndTime }
            section("Style of the selected text", $openStyle) { itemEditor }
            Button("Back to plain design", systemImage: "arrow.counterclockwise", role: .destructive) {
                project.resetDesign()
            }
            .font(.callout)
        }
        // A tap on a text in the preview selects it for styling
        .onChange(of: project.selectedTarget) { _, newTarget in
            if let newTarget, let key = ItemKey.key(for: newTarget) {
                selectedKey = key
                openStyle   = true
            }
        }
    }

    private func section<Content: View>(_ title: String, _ open: Binding<Bool>,
                                        @ViewBuilder content: () -> Content) -> some View {
        let inner: Content = content()
        return DisclosureGroup(isExpanded: open) {
            inner.padding(.top, 6)
        } label: {
            Text(title).font(.headline)
        }
    }

    // MARK: - Starter looks

    private var startLooks: some View {
        VStack(alignment: .leading, spacing: 6) {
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
            ForEach(0..<5, id: \.self) { (index: Int) in
                HStack(spacing: 8) {
                    Toggle("", isOn: onBinding(index)).labelsHidden()
                    TextField(extraPlaceholder(index), text: extraBinding(index))
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .focused($focused)
                }
            }
            caption("Header, subtitle, two extra lines and footer. Empty lines are not shown. Move them in the Layout tab.")
        }
    }

    private func extraPlaceholder(_ index: Int) -> String {
        switch index {
            case 0  : return "Header (top)"
            case 1  : return "Subtitle (under the title)"
            case 2  : return "Extra line (under the address)"
            case 4  : return "Extra line 2 (under the extra line)"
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
            HStack {
                Text("Language")
                Spacer()
                Picker("Language", selection: languageBinding) {
                    ForEach(PostDateLanguage.allCases) { (language: PostDateLanguage) in Text(language.title).tag(language) }
                }
                .labelsHidden()
            }
            TextField("Own date pattern (e.g. dd MMMM yyyy)", text: patternBinding(\.datePattern))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
            TextField("Own time pattern (e.g. HH:mm 'Uhr')", text: patternBinding(\.timePattern))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .focused($focused)
            caption("Pattern letters: dd day, MMMM month name, MMM short month, yyyy year, EEEE weekday, HH hour, mm minute. Fixed text goes in 'single quotes'. Month and weekday names follow the language. A pattern replaces the style above; capitals are switched on per text under \"Style of one text\" below.")
            TextField("Own date text (e.g. TONIGHT)", text: Binding(get: { project.dateText }, set: { (value: String) in project.dateText = value }))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            TextField("Own time text (e.g. TIP-OFF 7 PM)", text: Binding(get: { project.timeText }, set: { (value: String) in project.timeText = value }))
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            caption("Own texts replace the formatted date or time completely.")
        }
    }

    private var languageBinding: Binding<PostDateLanguage> {
        Binding(get: { PostDateLanguage(rawValue: project.textSettings.dateLanguage ?? "") ?? .en },
                set: { (value: PostDateLanguage) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.dateLanguage = value == .en ? nil : value.rawValue
                    project.textSettings = settings
                })
    }

    private func patternBinding(_ keyPath: WritableKeyPath<TextStyleSettings, String?>) -> Binding<String> {
        Binding(get: { project.textSettings[keyPath: keyPath] ?? "" },
                set: { (value: String) in
                    var settings: TextStyleSettings = project.textSettings
                    settings[keyPath: keyPath] = value.isEmpty ? nil : value
                    project.textSettings = settings
                })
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
         ItemKey.extra(1), ItemKey.extra(2), ItemKey.extra(3), ItemKey.extra(4), ItemKey.extra(5)]
    }

    private var itemEditor: some View {
        let key: String = selectedKey
        return VStack(alignment: .leading, spacing: 8) {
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
            .resetOnDoubleTap(number(key, \.scale, default: 1.0), to: 1.0)
            HStack {
                Text("Spacing")
                Slider(value: number(key, \.tracking, default: 0.0), in: 0...0.3)
            }
            .resetOnDoubleTap(number(key, \.tracking, default: 0.0), to: 0.0)

            Button { showIconPicker = true } label: {
                HStack {
                    Text("Icon")
                    Spacer()
                    iconPreview(project.itemStyle(key).icon ?? "", keepsColors: project.itemStyle(key).iconOriginal == true)
                    Image(systemName: "chevron.right").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .sheet(isPresented: $showIconPicker) {
                IconPickerSheet(current: project.itemStyle(key).icon ?? "",
                                keepsColors: project.itemStyle(key).iconOriginal == true,
                                onPick: { (value: String) in
                                    update(key) { (item: inout ItemStyle) in item.icon = value.isEmpty ? nil : value }
                                },
                                onKeepsColors: { (on: Bool) in
                                    update(key) { (item: inout ItemStyle) in item.iconOriginal = on ? true : nil }
                                })
            }
            if !(project.itemStyle(key).icon ?? "").isEmpty {
                Picker("Icon position", selection: flag(key, \.iconAfter)) {
                    Text("Before the text").tag(false)
                    Text("After the text").tag(true)
                }
                .pickerStyle(.segmented)
            }

            plateEditor(key)

            if key == ItemKey.title {
                titleColors
            }
        }
    }

    private func plateEditor(_ key: String) -> some View {
        PlateEditor(project: project, key: key)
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

    /// Small preview of the chosen icon in the row.
    @ViewBuilder
    private func iconPreview(_ value: String, keepsColors: Bool) -> some View {
        if value.isEmpty {
            Text("None").foregroundStyle(.secondary)
        } else if let id = IconItem.id(fromReference: value) {
            if let image = LogoStore.shared.image(named: IconItem.fileName(for: id)) {
                Image(uiImage: keepsColors ? image : image.withRenderingMode(.alwaysTemplate))
                    .resizable().scaledToFit().frame(width: 26, height: 26)
            } else {
                Text("Missing").foregroundStyle(.secondary)
            }
        } else {
            Image(systemName: value).font(.title3)
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(.secondary)
    }
}


/// Plate (box) behind a text: color, border, opacity, slant, rounded ends, full width.
/// Used by the Game Day design tab and by the title of the player post.
struct PlateEditor: View {
    @Bindable var project : EditorProject
    let key : String

    var body: some View {
        let hasPlate: Bool = project.itemStyle(key).plateHex != nil
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Box behind the text", isOn: Binding(
                get: { hasPlate },
                set: { (on: Bool) in
                    update { (item: inout ItemStyle) in
                        item.plateHex = on ? (project.homeLogoColorHex() ?? "#F26B21") : nil
                    }
                }))
            if hasPlate {
                HStack {
                    ColorPicker("Box color", selection: colorBinding(\.plateHex, fallback: "#F26B21"))
                    Button("From logo") {
                        if let hex = project.homeLogoColorHex() { update { (item: inout ItemStyle) in item.plateHex = hex } }
                    }
                    .font(.caption)
                    .disabled(project.homeLogoColorHex() == nil)
                }
                Toggle("Border", isOn: Binding(
                    get: { project.itemStyle(key).plateBorderHex != nil },
                    set: { (on: Bool) in update { (item: inout ItemStyle) in item.plateBorderHex = on ? "#FFFFFF" : nil } }))
                if project.itemStyle(key).plateBorderHex != nil {
                    ColorPicker("Border color", selection: colorBinding(\.plateBorderHex, fallback: "#FFFFFF"))
                }
                HStack {
                    Text("Opacity")
                    Slider(value: number(\.plateOpacity, default: 1.0), in: 0.2...1.0)
                }
                .resetOnDoubleTap(number(\.plateOpacity, default: 1.0), to: 1.0)
                HStack {
                    Text("Slant")
                    Slider(value: number(\.skew, default: 0.0), in: 0...0.5)
                }
                .resetOnDoubleTap(number(\.skew, default: 0.0), to: 0.0)
                Toggle("Rounded ends", isOn: flag(\.pill))
                Toggle("Full width", isOn: flag(\.plateWide))
            }
        }
    }

    private func update(_ change: (inout ItemStyle) -> Void) {
        var item: ItemStyle = project.itemStyle(key)
        change(&item)
        project.setItemStyle(item, key: key)
    }

    private func flag(_ keyPath: WritableKeyPath<ItemStyle, Bool?>) -> Binding<Bool> {
        Binding(get: { project.itemStyle(key)[keyPath: keyPath] == true },
                set: { (on: Bool) in update { (item: inout ItemStyle) in item[keyPath: keyPath] = on ? true : nil } })
    }

    private func number(_ keyPath: WritableKeyPath<ItemStyle, Double?>, default fallback: Double) -> Binding<Double> {
        Binding(get: { project.itemStyle(key)[keyPath: keyPath] ?? fallback },
                set: { (value: Double) in update { (item: inout ItemStyle) in item[keyPath: keyPath] = abs(value - fallback) < 0.001 ? nil : value } })
    }

    private func colorBinding(_ keyPath: WritableKeyPath<ItemStyle, String?>, fallback: String) -> Binding<Color> {
        Binding(get: { Color(hex: project.itemStyle(key)[keyPath: keyPath] ?? fallback) },
                set: { (color: Color) in update { (item: inout ItemStyle) in item[keyPath: keyPath] = color.hexString } })
    }
}
