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
        let selection: Set<MoveTarget> = project.selectionSet
        return HStack(spacing: 8) {
            // Pick several items: tap them one after the other, then align, distribute or group them
            Button { project.multiSelectMode.toggle() } label: {
                Image(systemName: project.multiSelectMode ? "checkmark.circle.fill" : "checkmark.circle")
                    .font(.subheadline.weight(.semibold))
                    .frame(width: 34, height: 30)
                    .foregroundStyle(project.multiSelectMode ? Color.black : Color.primary)
                    .background(project.multiSelectMode ? Color.orange : Color.secondary.opacity(0.18),
                                in: RoundedRectangle(cornerRadius: 8))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Select several items")

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(project.movableItems) { item in
                        let selected: Bool = selection.contains(item.target)
                        Button {
                            if project.multiSelectMode {
                                project.toggleSelection(item.target)
                            } else {
                                project.selectedTarget = project.selectedTarget == item.target ? nil : item.target
                            }
                        } label: {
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
