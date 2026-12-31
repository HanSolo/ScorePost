//
//  ItemEffectsEditor.swift
//  ScorePost
//
//  The effects of one Game Day text: capitals, shadow, lines left and right, letter spacing, icon, box behind
//  the text and (title only) a second color for the last word. Size, color, filled/outlined, border, font and
//  rotation are in the shared part controls; this is what comes on top.
//

import SwiftUI


struct ItemEffectsEditor: View {
    @Bindable var project : EditorProject
    let key : String
    @State private var showIconPicker: Bool = false

    var body: some View {
        KitSection("Decoration", key: "element.decoration", open: false) {
            KitRow("Capitals") { Toggle("Capitals", isOn: flag(\.uppercase)).labelsHidden() }
            KitRow("Shadow") { Toggle("Shadow", isOn: flag(\.shadow)).labelsHidden() }
            KitRow("Lines left and right") { Toggle("Lines left and right", isOn: flag(\.rules)).labelsHidden() }
            ParamSlider(title: "Spacing", value: number(\.tracking, default: 0.0), range: 0...0.3, reset: 0.0)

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
                                    update { (item: inout ItemStyle) in item.icon = value.isEmpty ? nil : value }
                                },
                                onKeepsColors: { (on: Bool) in
                                    update { (item: inout ItemStyle) in item.iconOriginal = on ? true : nil }
                                })
            }
            if !(project.itemStyle(key).icon ?? "").isEmpty {
                Picker("Icon position", selection: flag(\.iconAfter)) {
                    Text("Before the text").tag(false)
                    Text("After the text").tag(true)
                }
                .pickerStyle(.segmented)
            }

            PlateEditor(project: project, key: key)

            if key == ItemKey.title {
                titleColors
            }
        }
    }

    private var titleColors: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Last word in another color", isOn: Binding(
                get: { project.itemStyle(key).fill2Hex != nil },
                set: { (on: Bool) in
                    update { (item: inout ItemStyle) in
                        item.fill2Hex = on ? (project.homeLogoColorHex() ?? "#FFC800") : nil
                        if !on { item.outline2 = nil }
                    }
                }))
            if project.itemStyle(key).fill2Hex != nil {
                HStack {
                    ColorPicker("Color of the last word", selection: colorBinding(\.fill2Hex, fallback: "#FFC800"))
                    Button("From logo") {
                        if let hex = project.homeLogoColorHex() { update { (item: inout ItemStyle) in item.fill2Hex = hex } }
                    }
                    .font(.caption)
                    .disabled(project.homeLogoColorHex() == nil)
                }
                Toggle("Last word as outline", isOn: flag(\.outline2))
            }
            InfoNote(text: "The title needs at least two words for a second color.")
        }
    }

    // MARK: - Bindings into the item style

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
}
