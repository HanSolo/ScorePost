//
//  StylePanel.swift
//  ScorePost
//
//  The "Style" tab: the look of the whole post. Saved looks and starter looks, overlay and format, the arrangement
//  of the logos, logo sizes, sponsors, photo look, and (Game Day) team names and separator.
//  The texts themselves are in the "Elements" tab.
//

import SwiftUI


extension ControlsPanel {

    var stylePanel: some View {
        let kind: TemplateKind = project.template.kind
        return VStack(alignment: .leading, spacing: 14) {
            SavedLooksView(project: project)

            KitSection("Overlay and format", key: "style.overlay") { overlaySection }
            KitSection("Arrangement", key: "style.arrangement") { arrangementSection }
            if kind != .player && project.showLogos {
                KitSection("Logos", key: "style.logos") { logosSection }
            }
            if kind == .gameDay {
                KitSection("Team names and separator", key: "style.names", open: false) { namesAndSeparator }
            }
            KitSection("Sponsors", key: "style.sponsors", open: false) { sponsorsSection }
            KitSection("Photo look", key: "style.photolook", open: false) { photoLook }
        }
    }

    // MARK: Overlay and format

    var overlaySection: some View {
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

            // How dark the built-in overlay (or the colored gradient under another overlay) makes the photo
            if case .builtIn = project.maskChoice {
                sizeSlider("Darkness", value: $project.overlayDim, range: 0...1, reset: project.template.kind == .gameDay ? 0.4 : 1.0)
            } else if project.overlayHex != nil {
                sizeSlider("Darkness", value: $project.overlayDim, range: 0...1, reset: project.template.kind == .gameDay ? 0.4 : 1.0)
            }
        }
    }

    // MARK: Arrangement

    var arrangementSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if project.template.kind == .gameDay {
                Picker("Logo placement", selection: $project.logosFree) {
                    Text("Grouped").tag(false)
                    Text("Free").tag(true)
                }
                .pickerStyle(.segmented)
                Picker("Logos", selection: $project.logosVertical) {
                    Text("Side by side").tag(false)
                    Text("Stacked").tag(true)
                }
                .pickerStyle(.segmented)
                if project.logosFree {
                    caption("Free: drag each logo in the preview. Side by side or stacked sets where they start.")
                }
            } else if project.customMask == nil {
                KitRow("Arrangement") {
                    Picker("Layout", selection: $project.orientation) {
                        ForEach(LayoutOrientation.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.menu)
                }
                // Halftime/final in a row: logos beside the scores, or each logo above its score
                if project.template.kind != .player && project.showLogos && project.orientation.isHorizontal {
                    Picker("Logo position", selection: $project.logosAbove) {
                        Text("Logos beside").tag(false)
                        Text("Logos above").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
            } else {
                caption("The arrangement (\(project.orientation.title.lowercased())) is set by the overlay.")
            }
        }
    }

    // MARK: Logos

    var logosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Picker("Logo size", selection: $project.logoSize) {
                ForEach(LogoSize.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            logoScaleSliders(home: true, away: true)
        }
    }

    /// Each logo on its own (e.g. a bigger home logo).
    func logoScaleSliders(home: Bool, away: Bool) -> some View {
        let homeScale: Binding<Double> = Binding<Double>(
            get: { project.logoScale(home: true) },
            set: { (value: Double) in project.setLogoScale(value, home: true) })
        let awayScale: Binding<Double> = Binding<Double>(
            get: { project.logoScale(home: false) },
            set: { (value: Double) in project.setLogoScale(value, home: false) })
        return VStack(alignment: .leading, spacing: 10) {
            if home { sizeSlider("Home logo", value: homeScale, range: 0.4...1.6) }
            if away { sizeSlider("Away logo", value: awayScale, range: 0.4...1.6) }
        }
    }

    // MARK: Team names and separator (Game Day)

    var namesAndSeparator: some View {
        VStack(alignment: .leading, spacing: 10) {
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

    // MARK: Sponsors

    var sponsorsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sponsorRow("Sponsor", sponsor: project.activeSponsor, pick: pickSponsor)
            if project.activeSponsor != nil {
                sizeSlider("Sponsor size", value: $project.sponsorScale, range: 0.08...0.5, reset: 0.22)
            }
            // Halftime/final: an optional second sponsor logo
            if project.template.kind != .gameDay {
                sponsorRow("2nd sponsor", sponsor: project.activeSponsor2, pick: pickSponsor2)
                if project.activeSponsor2 != nil {
                    sizeSlider("2nd size", value: $project.sponsor2Scale, range: 0.08...0.5, reset: 0.22)
                }
            }
        }
    }

    func sponsorRow(_ title: String, sponsor: SponsorRef?, pick: @escaping () -> Void) -> some View {
        KitRow(title) {
            Button { pick() } label: {
                HStack(spacing: 6) {
                    if let sponsor, let image = LogoStore.shared.image(named: sponsor.fileName) {
                        Image(uiImage: image).resizable().scaledToFit().frame(width: 36, height: 22)
                    }
                    Text(sponsor?.name ?? "None").lineLimit(1)
                    Image(systemName: "chevron.up.chevron.down").font(.caption2)
                }
            }
        }
    }
}


/// Starter looks (Game Day), the looks the user saved, copying a style to the other posts and going back to plain.
struct SavedLooksView: View {
    @Bindable var project : EditorProject
    @State private var askName: Bool = false
    @State private var name: String = ""

    var body: some View {
        KitSection("Looks", key: "style.looks", open: false) {
            VStack(alignment: .leading, spacing: 12) {
                if project.template.kind == .gameDay { starterLooks }

                let mine: [SavedLook] = project.savedLooks.filter { (entry: SavedLook) -> Bool in entry.kind == project.template.kind.rawValue }
                if !mine.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("My looks").font(.subheadline.weight(.semibold))
                        ForEach(mine) { (entry: SavedLook) in
                            HStack(spacing: 10) {
                                Button { project.applySavedLook(entry) } label: {
                                    HStack {
                                        Image(systemName: "wand.and.stars")
                                        Text(entry.name).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                Button(role: .destructive) { project.deleteSavedLook(entry) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("Delete \(entry.name)")
                            }
                            .padding(10)
                            .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button { name = ""; askName = true } label: {
                        Label("Save this look", systemImage: "square.and.arrow.down.on.square")
                    }
                    .buttonStyle(.bordered)

                    Menu {
                        ForEach(otherKinds, id: \.self) { (kind: TemplateKind) in
                            Button("Copy style to \(title(of: kind))") { project.copyStyle(to: kind) }
                        }
                        if project.canCopyLayout {
                            Divider()
                            ForEach(otherKinds.filter { (kind: TemplateKind) -> Bool in kind == .halftime || kind == .final },
                                    id: \.self) { (kind: TemplateKind) in
                                Button("Copy style and layout to \(title(of: kind))") { project.copyStyleAndLayout(to: kind) }
                            }
                        }
                    } label: {
                        Label("Copy style to…", systemImage: "doc.on.doc")
                    }
                    .buttonStyle(.bordered)
                }
                InfoNote(text: "A saved look keeps colors, sizes, overlay and positions of this kind of post, but not texts, scores or photos. \"Copy style\" puts the text colors, fonts, sizes, effects, overlay darkness and photo look on another kind of post. Between Halftime and Final, \"Copy style and layout\" also copies the arrangement, logo sizes, groups and the positions of all elements.")

                if project.template.kind == .gameDay {
                    Button("Back to plain design", systemImage: "arrow.counterclockwise", role: .destructive) {
                        project.resetDesign()
                    }
                    .font(.callout)
                }
            }
        }
        .alert("Save this look", isPresented: $askName) {
            TextField("Name", text: $name)
            Button("Save") {
                let trimmed: String = name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { project.saveCurrentLook(named: trimmed) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Give the look a name, for example \"Home game dark\".")
        }
    }

    private var otherKinds: [TemplateKind] {
        [TemplateKind.halftime, .final, .gameDay, .player].filter { (kind: TemplateKind) -> Bool in kind != project.template.kind }
    }

    private func title(of kind: TemplateKind) -> String {
        switch kind {
            case .halftime : return "Halftime"
            case .final    : return "Final"
            case .gameDay  : return "Game Day"
            case .player   : return "Player"
        }
    }

    private var starterLooks: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Starter looks").font(.subheadline.weight(.semibold))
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
            InfoNote(text: "A starter look only sets the design options (and uses the color of the home logo). You can change everything afterwards.")
        }
    }
}
