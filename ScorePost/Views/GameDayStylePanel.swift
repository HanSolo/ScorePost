//
//  GameDayStylePanel.swift
//  ScorePost
//
//  The box (plate) behind a text, shared by the Game Day texts and the title of the player post.
//  (The old Game Day "Design" tab is gone: its parts moved to the Match, Style and Elements tabs.)
//

import SwiftUI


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
                ParamSlider(title: "Opacity", value: number(\.plateOpacity, default: 1.0), range: 0.2...1.0, reset: 1.0)
                ParamSlider(title: "Slant", value: number(\.skew, default: 0.0), range: 0...0.5, reset: 0.0)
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
