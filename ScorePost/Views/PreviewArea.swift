//
//  PreviewArea.swift
//  ScorePost
//
//  Shows the canvas scaled to fit and lets the user pan (drag), zoom (pinch) and
//  reset (double tap) the photo underneath the mask.
//

import SwiftUI


struct PreviewArea: View {
    let project      : EditorProject
    let showSafeZone : Bool

    @State private var gestureBase: PhotoTransform?
    @State private var textDrag: (target: MoveTarget, base: SlotOffset)?
    @State private var dragBases: [MoveTarget: SlotOffset] = [:]
    /// true from the first change of a drag until it is finished (also when the system cancels it).
    /// Last time a drag moved: a tap that comes right after it belongs to that drag (mouse up) and selects nothing.
    @State private var dragMovedAt: Date = Date.distantPast
    @State private var gestureLive: Bool = false
    /// Switches back to false by itself when the gesture ends or is cancelled, even if `onEnded` is never called
    /// (with a mouse on the Mac a drag can end without it, and the old target stayed in use).
    @GestureState private var gestureTouching: Bool = false
    @State private var showMoveHint: Bool = false
    /// How many times the move hint was shown (it only appears for the first few photos).
    @AppStorage("ScorePost.moveHintCount") private var moveHintCount: Int = 0

    var body: some View {
        GeometryReader { geo in
            let size  = project.format.size
            let scale = max(0.01, min(geo.size.width / size.width, geo.size.height / size.height))

            ZStack(alignment: .topLeading) {
                CanvasView(project: project)
                    .scaleEffect(scale, anchor: .topLeading)

                if project.textEditing {
                    let selection: Set<MoveTarget> = project.selectionSet
                    ForEach(project.movableItems) { item in
                        let r = item.rect.rect(in: size)
                        // The selected items have a solid frame, the others are dashed and fainter
                        let active: Bool = selection.contains(item.target)
                        let anySelected: Bool = !selection.isEmpty
                        RoundedRectangle(cornerRadius: 4)
                            .strokeBorder(Color.orange.opacity(active ? 1 : (anySelected ? 0.4 : 0.9)),
                                          style: active ? StrokeStyle(lineWidth: 2.5)
                                                        : StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                            .frame(width: r.width * scale, height: r.height * scale)
                            .rotationEffect(.degrees(item.angle))
                            .offset(x: r.minX * scale, y: r.minY * scale)
                    }
                    .allowsHitTesting(false)

                    // Grid (only if switched on): faint while editing, clearer while dragging
                    if project.gridOn {
                        let stepX: CGFloat = CGFloat(project.gridStep) * size.width * scale
                        let width: CGFloat = size.width * scale
                        let height: CGFloat = size.height * scale
                        Path { path in
                            var x: CGFloat = stepX
                            while x < width - 0.5 {
                                path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: height))
                                x += stepX
                            }
                            var y: CGFloat = stepX
                            while y < height - 0.5 {
                                path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: width, y: y))
                                y += stepX
                            }
                        }
                        .stroke(Color.white.opacity(textDrag == nil ? 0.18 : 0.38), lineWidth: 0.5)
                        .allowsHitTesting(false)
                    }

                    // Lines where the dragged item lines up with another item
                    ForEach(project.snapGuide.linesX, id: \.self) { x in
                        Rectangle().fill(Color.pink)
                            .frame(width: 1.5, height: size.height * scale)
                            .offset(x: x * size.width * scale - 0.75)
                            .allowsHitTesting(false)
                    }
                    // The item sits exactly on an edge of the safe zone
                    ForEach(project.snapGuide.safeX, id: \.self) { x in
                        Rectangle().fill(Color.blue)
                            .frame(width: 2.5, height: size.height * scale)
                            .offset(x: x * size.width * scale - 1.25)
                            .allowsHitTesting(false)
                    }
                    ForEach(project.snapGuide.safeY, id: \.self) { y in
                        Rectangle().fill(Color.blue)
                            .frame(width: size.width * scale, height: 2.5)
                            .offset(y: y * size.height * scale - 1.25)
                            .allowsHitTesting(false)
                    }
                    ForEach(project.snapGuide.linesY, id: \.self) { y in
                        Rectangle().fill(Color.pink)
                            .frame(width: size.width * scale, height: 1.5)
                            .offset(y: y * size.height * scale - 0.75)
                            .allowsHitTesting(false)
                    }
                }

                // Center guides: while an item or the photo sits exactly in the middle of the canvas
                if project.snapGuide.vertical {
                    Rectangle().fill(Color.cyan)
                        .frame(width: 1.5, height: size.height * scale)
                        .offset(x: size.width * scale / 2 - 0.75)
                        .allowsHitTesting(false)
                }
                if project.snapGuide.horizontal {
                    Rectangle().fill(Color.cyan)
                        .frame(width: size.width * scale, height: 1.5)
                        .offset(y: size.height * scale / 2 - 0.75)
                        .allowsHitTesting(false)
                }

                // Hint after loading a photo: it can be moved and zoomed
                if showMoveHint {
                    moveHint
                }

                // Name of the selected item (or the number of selected items) with a button to deselect
                if project.textEditing, let item = project.selectedItem {
                    selectionPill(item: item, size: size, scale: scale)
                }

                if showSafeZone, let window = project.format.safeWindow {
                    let w: CGFloat = size.width * scale
                    let h: CGFloat = size.height * scale
                    let zone: CGRect = CGRect(x: window.minX * w, y: window.minY * h, width: window.width * w, height: window.height * h)
                    ZStack {
                        // Dimmed outside the zone, plus lines: a dark photo hides the dimming
                        Path { (path: inout Path) in
                            path.addRect(CGRect(x: 0, y: 0, width: w, height: h))
                            path.addRect(zone)
                        }
                        .fill(Color.black.opacity(0.5), style: FillStyle(eoFill: true))
                        safeZoneLines(zone, width: w, height: h)
                            .stroke(Color.white.opacity(0.65), lineWidth: 3.5)
                        safeZoneLines(zone, width: w, height: h)
                            .stroke(Color.red, style: StrokeStyle(lineWidth: 1.8, dash: [7, 4]))
                    }
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)
                }
            }
            .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .onTapGesture(count: 2) {
                if project.textEditing {
                    if project.selectedItem != nil {
                        project.resetSelectedOffsets()
                    } else {
                        project.resetOffsets()
                    }
                } else {
                    project.transform = PhotoTransform()
                    project.commitTransform()
                }
            }
            .onTapGesture(count: 1) { (location: CGPoint) in
                // The end of a drag can also count as a tap (mouse): it must not toggle or change the selection
                if Date().timeIntervalSince(dragMovedAt) < 0.4 { return }
                if project.textEditing {
                    tapSelect(at: CGPoint(x: location.x / scale, y: location.y / scale), previewScale: scale)
                }
            }
            .gesture(photoGesture(previewScale: scale))
            .onChange(of: project.photoLoadCount) { _, _ in showHintForNewPhoto() }
            .onChange(of: gestureTouching) { _, touching in
                if !touching { finishGesture() }
            }
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    /// Frame around everything that is selected (several items, or a group).
    private func selectionBox(first: EditorProject.MoveItem, size: CGSize) -> CGRect {
        let selection: Set<MoveTarget> = project.selectionSet
        var box: CGRect = first.rect.rect(in: size)
        for entry in project.movableItems where selection.contains(entry.target) {
            box = box.union(entry.rect.rect(in: size))
        }
        return box
    }

    /// The orange name tag above the selection; its x button deselects.
    private func selectionPill(item: EditorProject.MoveItem, size: CGSize, scale: CGFloat) -> some View {
        let count: Int = project.selectionSet.count
        let box: CGRect = selectionBox(first: item, size: size)
        let above: Bool = box.minY * scale >= 26
        let title: String = count > 1 ? "\(count) selected" : item.target.label
        let posY: CGFloat = above ? box.minY * scale - 26 : min(box.maxY * scale + 2, size.height * scale - 26)
        return Button { project.selectedTarget = nil } label: {
            HStack(spacing: 4) {
                Text(title)
                Image(systemName: "xmark.circle.fill")
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.black)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Color.orange, in: Capsule())
        }
        .buttonStyle(.plain)
        .offset(x: max(0, box.minX * scale), y: posY)
    }

    /// Drag + pinch in one gesture, so both can change the transform without fighting each other.
    private func photoGesture(previewScale s: CGFloat) -> some Gesture {
        DragGesture()
            .simultaneously(with: MagnifyGesture())
            .updating($gestureTouching) { _, state, _ in state = true }
            .onChanged { value in
                gestureLive = true
                dragMovedAt = Date()
                // Style and Elements tabs: a drag moves items. Photo and Match tabs: it moves the photo
                if project.textEditing {
                    dragText(value.first, previewScale: s)
                    return
                }
                guard let photo = project.photo else { return }
                if showMoveHint { showMoveHint = false }
                let canvas = project.format.size
                let base   = gestureBase ?? project.transform
                gestureBase = base

                // Zoom, keeping the point under the pinch fixed
                var t        = base
                t.scale      = base.scale * (value.second?.magnification ?? 1)
                t.scale      = min(max(t.scale, PhotoTransform.minScale), PhotoTransform.maxScale)
                // Close to 100 % the size snaps back to the start size
                if value.second != nil, abs(t.scale - 1) < 0.03 {
                    if project.transform.scale != 1 { UISelectionFeedbackGenerator().selectionChanged() }
                    t.scale = 1
                }
                let d0       = base.displaySize(photoSize: photo.size, canvas: canvas)
                let d1       = t.displaySize(photoSize: photo.size, canvas: canvas)
                let anchor   = value.second?.startAnchor ?? .center
                let ax       = (anchor.x - 0.5) * canvas.width
                let ay       = (anchor.y - 0.5) * canvas.height
                var cx       = base.center.x + ax / d0.width  - ax / d1.width
                var cy       = base.center.y + ay / d0.height - ay / d1.height

                // Pan (screen points -> canvas pixels -> photo fraction)
                let drag = value.first?.translation ?? .zero
                cx -= drag.width  / s / d1.width
                cy -= drag.height / s / d1.height

                // The middle of the photo snaps to the middle of the canvas (cyan guide lines)
                var guide: EditorProject.SnapGuide = EditorProject.SnapGuide()
                let reach: CGFloat = 10 / s
                if abs((0.5 - cx) * d1.width) < reach { cx = 0.5; guide.vertical = true }
                if abs((0.5 - cy) * d1.height) < reach { cy = 0.5; guide.horizontal = true }
                if (guide.vertical && !project.snapGuide.vertical) || (guide.horizontal && !project.snapGuide.horizontal) {
                    UISelectionFeedbackGenerator().selectionChanged()
                }
                if guide != project.snapGuide { project.snapGuide = guide }

                t.center          = CGPoint(x: cx, y: cy)
                project.transform = t.clamped(photoSize: photo.size, canvas: canvas)
            }
            .onEnded { _ in finishGesture() }
    }

    /// Ends a drag: stores the new positions or the photo transform. Safe to call twice.
    private func finishGesture() {
        guard gestureLive || textDrag != nil || gestureBase != nil else { return }
        dragMovedAt = Date()
        if textDrag != nil {
            project.commitOffsets()
            project.endMove()
            textDrag = nil
            dragBases = [:]
        }
        gestureBase = nil
        gestureLive = false
        if project.snapGuide != EditorProject.SnapGuide() { project.snapGuide = EditorProject.SnapGuide() }
        project.commitTransform()
    }

    /// The four-arrow symbol shown for a moment after a photo was loaded.
    private var moveHint: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                .font(.system(size: 34, weight: .semibold))
            Text("Drag to move, pinch to zoom")
                .font(.caption.weight(.semibold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
        .transition(.opacity)
        .allowsHitTesting(false)
    }

    private func showHintForNewPhoto() {
        guard project.photo != nil, moveHintCount < 4 else { return }
        moveHintCount += 1
        withAnimation(.easeOut(duration: 0.25)) { showMoveHint = true }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            withAnimation(.easeIn(duration: 0.4)) { showMoveHint = false }
        }
    }

    /// The lines along the edges of the safe zone (only where it cuts something off).
    private func safeZoneLines(_ zone: CGRect, width: CGFloat, height: CGFloat) -> Path {
        Path { (path: inout Path) in
            if zone.minX > 0.5 {
                path.move(to: CGPoint(x: zone.minX, y: 0)); path.addLine(to: CGPoint(x: zone.minX, y: height))
                path.move(to: CGPoint(x: zone.maxX, y: 0)); path.addLine(to: CGPoint(x: zone.maxX, y: height))
            }
            if zone.minY > 0.5 {
                path.move(to: CGPoint(x: 0, y: zone.minY)); path.addLine(to: CGPoint(x: width, y: zone.minY))
                path.move(to: CGPoint(x: 0, y: zone.maxY)); path.addLine(to: CGPoint(x: width, y: zone.maxY))
            }
        }
    }

    /// A tap selects an item: the smallest frame under the finger, or the nearest one within about 20 points.
    /// Tapping the same spot again selects the next item that lies there. A tap on nothing deselects.
    private func tapSelect(at point: CGPoint, previewScale s: CGFloat) {
        let canvas: CGSize = project.format.size
        let items: [EditorProject.MoveItem] = project.movableItems
        var candidates: [EditorProject.MoveItem] = items.filter { $0.rect.rect(in: canvas).contains(point) }
        candidates.sort { area($0.rect.rect(in: canvas)) < area($1.rect.rect(in: canvas)) }
        if candidates.isEmpty {
            let reach: CGFloat = 20 / s
            candidates = items.filter { distance(point, to: $0.rect.rect(in: canvas)) <= reach }
            candidates.sort { distance(point, to: $0.rect.rect(in: canvas)) < distance(point, to: $1.rect.rect(in: canvas)) }
        }
        guard !candidates.isEmpty else {
            // A tap on nothing deselects, except while several items are being picked
            if !project.multiSelectMode { project.selectedTarget = nil }
            return
        }
        if project.multiSelectMode {
            project.toggleSelection(candidates[0].target)
            return
        }
        if let current = project.selectedTarget,
           let index = candidates.firstIndex(where: { $0.target == current }) {
            project.selectedTarget = candidates[(index + 1) % candidates.count].target
        } else {
            project.selectedTarget = candidates[0].target
        }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    /// Moves the selected item, wherever on the preview the finger touched down. Without a selection nothing moves.
    private func dragText(_ drag: DragGesture.Value?, previewScale s: CGFloat) {
        guard let drag else { return }
        let canvas = project.format.size

        // Another item was selected since this drag began (or the last drag was never closed): start again
        if let active = textDrag, active.target != project.selectedItem?.target {
            project.commitOffsets()
            project.endMove()
            textDrag = nil
            dragBases = [:]
        }

        if textDrag == nil {
            guard let target = project.selectedItem?.target else { return }
            textDrag = (target, project.offset(for: target))
            // Everything that is selected (several items, or a group) moves together
            var bases: [MoveTarget: SlotOffset] = [:]
            for member in project.selectionSet { bases[member] = project.offset(for: member) }
            if bases[target] == nil { bases[target] = project.offset(for: target) }
            dragBases = bases
            project.beginMove(target)
        }
        guard let active = textDrag else { return }

        let moveX: Double = Double(drag.translation.width  / s / canvas.width)
        let moveY: Double = Double(drag.translation.height / s / canvas.height)
        project.moveSelection(primary: active.target, bases: dragBases, dx: moveX, dy: moveY)
    }

    private func area(_ r: CGRect) -> CGFloat { r.width * r.height }

    private func distance(_ p: CGPoint, to r: CGRect) -> CGFloat {
        let dx = max(r.minX - p.x, 0, p.x - r.maxX)
        let dy = max(r.minY - p.y, 0, p.y - r.maxY)
        return hypot(dx, dy)
    }
}
