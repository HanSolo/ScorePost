//
//  MaskViews.swift
//  ScorePost
//
//  Overlay (mask) picker for the editor, overlay rows for the library, and the editor for an
//  imported overlay: name, orientation and the "content box" where logos and scores go.
//

import SwiftUI
import SwiftData


extension CanvasFormat {
    var shortTitle: String {
        switch self {
            case .portrait4x5 : return "4:5"
            case .portrait3x4 : return "3:4"
            case .square      : return "1:1"
            case .landscape   : return "1.91:1"
            case .wide16x9    : return "16:9"
            case .story       : return "9:16"
        }
    }
}


struct MaskThumbnail: View {
    let fileName: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#3A5A80"), Color(hex: "#1B2A41")], startPoint: .top, endPoint: .bottom)
            if let image = MaskStore.shared.thumbnail(for: fileName) {
                Image(uiImage: image).resizable().scaledToFit()
            }
        }
        .frame(width: 44, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}


struct MaskRow: View {
    let name        : String
    let fileName    : String
    let format      : CanvasFormat
    let orientation : LayoutOrientation

    init(mask: MaskItem) {
        self.name        = mask.name
        self.fileName    = mask.fileName
        self.format      = mask.format
        self.orientation = mask.orientation
    }

    var body: some View {
        HStack(spacing: 12) {
            MaskThumbnail(fileName: fileName)
            VStack(alignment: .leading) {
                Text(name)
                Text("\(format.shortTitle) · \(orientation.title)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}


// MARK: - Picker used in the editor

struct MaskPickerSheet: View {
    let current : MaskChoice
    let onPick  : (MaskChoice) -> Void

    @Query(sort: \MaskItem.name) private var masks: [MaskItem]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                optionRow("Built-in", detail: "Generated, works in every format", selected: current == .builtIn) { pick(.builtIn) }
                optionRow("No overlay", detail: "Photo only, with logos and scores", selected: current == .noOverlay) { pick(.noOverlay) }

                Section("Your overlays") {
                    ForEach(masks) { mask in
                        Button { pick(.custom(MaskRef(mask))) } label: {
                            HStack {
                                MaskRow(mask: mask)
                                Spacer()
                                if isSelected(mask) { Image(systemName: "checkmark").foregroundStyle(.tint) }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    if masks.isEmpty {
                        Text("Import PNG overlays in the Library (Settings).").foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Overlay")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func isSelected(_ mask: MaskItem) -> Bool {
        if case .custom(let ref) = current { return ref.id == mask.id }
        return false
    }

    private func pick(_ choice: MaskChoice) {
        onPick(choice)
        dismiss()
    }

    private func optionRow(_ title: String, detail: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading) {
                    Text(title)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if selected { Image(systemName: "checkmark").foregroundStyle(.tint) }
            }
        }
        .buttonStyle(.plain)
    }
}


// MARK: - Editing an imported overlay

struct MaskEditView: View {
    @Bindable var mask: MaskItem

    private var orientationBinding: Binding<LayoutOrientation> {
        Binding(get: { mask.orientation },
                set: { newValue in
                    mask.orientation = newValue
                    detectBox()
                })
    }

    var body: some View {
        VStack(spacing: 12) {
            BoxEditor(mask: mask)
                .padding(.horizontal)

            VStack(alignment: .leading, spacing: 10) {
                TextField("Name", text: $mask.name)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)

                Picker("Orientation", selection: orientationBinding) {
                    ForEach(LayoutOrientation.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.menu)

                HStack {
                    Text("Format: \(mask.format.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Detect box", systemImage: "wand.and.stars") { detectBox() }
                        .buttonStyle(.bordered)
                        .font(.caption)
                }

                Text("Logos and scores are placed inside the orange box. Drag the box to move it, drag the dot to resize it. Dashed outlines show where the logos and scores will land.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
        .navigationTitle(mask.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func detectBox() {
        if let box = MaskProcessor.detectBox(fileName: mask.fileName, format: mask.format, orientation: mask.orientation) {
            mask.box = box
        }
    }
}


/// Shows the overlay over a sample background with the content box on top.
/// The dashed outlines are the slots the layout engine would use for this box.
struct BoxEditor: View {
    let mask: MaskItem

    @State private var moveStart   : NormalizedRect?
    @State private var resizeStart : NormalizedRect?

    var body: some View {
        GeometryReader { geo in
            let canvas = mask.format.size
            let s      = max(0.01, min(geo.size.width / canvas.width, geo.size.height / canvas.height))
            let pw     = canvas.width  * s
            let ph     = canvas.height * s
            let pSize  = CGSize(width: pw, height: ph)
            let box    = mask.box.rect(in: pSize)
            let slots  = SampleTemplates.scoreSlots(mask.format, orientation: mask.orientation, box: mask.box)

            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: "#3A5A80"), Color(hex: "#1B2A41")], startPoint: .top, endPoint: .bottom)
                    .frame(width: pw, height: ph)

                if let image = MaskStore.shared.thumbnail(for: mask.fileName, maxPixel: 1400) {
                    Image(uiImage: image)
                        .resizable()
                        .frame(width: pw, height: ph)
                }

                ForEach(slots) { slot in
                    let r = slot.rect.rect(in: pSize)
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                        .overlay(
                            Text(slot.kind.isScore ? "88" : "logo")
                                .font(.system(size: max(8, min(r.height * 0.4, 26)), weight: .bold))
                                .foregroundStyle(.white)
                                .minimumScaleFactor(0.4)
                        )
                        .frame(width: r.width, height: r.height)
                        .offset(x: r.minX, y: r.minY)
                        .allowsHitTesting(false)
                }

                Rectangle()
                    .fill(Color.orange.opacity(0.10))
                    .overlay(Rectangle().stroke(Color.orange, lineWidth: 3))
                    .frame(width: box.width, height: box.height)
                    .offset(x: box.minX, y: box.minY)
                    .gesture(moveGesture(pw, ph))

                Circle()
                    .fill(Color.orange)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2))
                    .frame(width: 30, height: 30)
                    .position(x: box.maxX, y: box.maxY)
                    .gesture(resizeGesture(pw, ph))
            }
            .frame(width: pw, height: ph, alignment: .topLeading)
            .coordinateSpace(name: "boxCanvas")
            .position(x: geo.size.width / 2, y: geo.size.height / 2)
        }
    }

    // The gestures measure in the canvas coordinate space, which does not move while the box moves
    // (in the box's own local space the translation would jitter).

    private func moveGesture(_ pw: CGFloat, _ ph: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("boxCanvas"))
            .onChanged { value in
                let base = moveStart ?? mask.box
                moveStart = base
                var b = base
                b.x = min(max(base.x + Double(value.translation.width  / pw), 0), 1 - base.width)
                b.y = min(max(base.y + Double(value.translation.height / ph), 0), 1 - base.height)
                mask.box = b
            }
            .onEnded { _ in moveStart = nil }
    }

    private func resizeGesture(_ pw: CGFloat, _ ph: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("boxCanvas"))
            .onChanged { value in
                let base = resizeStart ?? mask.box
                resizeStart = base
                var b = base
                b.width  = min(max(base.width  + Double(value.translation.width  / pw), 0.08), 1 - base.x)
                b.height = min(max(base.height + Double(value.translation.height / ph), 0.05), 1 - base.y)
                mask.box = b
            }
            .onEnded { _ in resizeStart = nil }
    }
}
