//
//  SelectionBar.swift
//  ScorePost
//
//  Layout tool: chips with the names of all movable items (a sure way to select a tiny or covered item)
//  and four arrows that move the selected item by one grid cell (half a percent without grid).
//

import SwiftUI


struct SelectionBar: View {
    let project: EditorProject

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(project.movableItems) { item in
                        let selected: Bool = project.selectedTarget == item.target
                        Button { project.selectedTarget = selected ? nil : item.target } label: {
                            Text(item.target.label)
                                .font(.caption.weight(.medium))
                                .lineLimit(1)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .foregroundStyle(selected ? Color.black : Color.primary)
                                .background(selected ? Color.orange : Color.secondary.opacity(0.18), in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if project.selectedItem != nil {
                HStack(spacing: 2) {
                    arrow("arrow.left")  { project.nudge(dx: -1, dy: 0) }
                    arrow("arrow.up")    { project.nudge(dx: 0, dy: -1) }
                    arrow("arrow.down")  { project.nudge(dx: 0, dy: 1) }
                    arrow("arrow.right") { project.nudge(dx: 1, dy: 0) }
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }

    private func arrow(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.subheadline.weight(.semibold))
                .frame(width: 34, height: 30)
                .background(Color.secondary.opacity(0.18), in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}
