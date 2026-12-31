//
//  LibraryView.swift
//  ScorePost
//
//  Teams (logos) and fonts. Logos are normalized on import: transparent padding is
//  trimmed and the logo is fitted into a square PNG of at most 512 px.
//

import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers


struct LibraryView: View {
    private enum ImportKind { case logos, font, overlays, sponsors, icons, package }

    /// Back to the editor (the Library is opened from the Settings).
    var onClose: (() -> Void)? = nil

    @Environment(\.modelContext) private var context
    @Query(sort: \Team.name) private var allTeams: [Team]
    @Query(sort: \MaskItem.name) private var masks: [MaskItem]
    @Query(sort: \Sponsor.name) private var sponsors: [Sponsor]
    @Query(sort: \IconItem.name) private var icons: [IconItem]
    @AppStorage(LeagueScope.activeKey) private var activeLeague = ""

    // Collapsed state of the sections (remembered)
    @AppStorage("ScorePost.library.teamsOpen")    private var teamsOpen    = true
    @AppStorage("ScorePost.library.sponsorsOpen") private var sponsorsOpen = true
    @AppStorage("ScorePost.library.overlaysOpen") private var overlaysOpen = true
    @AppStorage("ScorePost.library.iconsOpen")    private var iconsOpen    = true
    @AppStorage("ScorePost.library.builtinOpen")  private var builtinOpen  = true
    @AppStorage("ScorePost.library.fontsOpen")    private var fontsOpen    = true

    @State private var logoItems      : [PhotosPickerItem] = []
    @State private var showLogoPhotos = false
    /// What the Photos picker was opened for (logos, overlays or sponsor logos).
    @State private var photosKind     : ImportKind = .logos
    @State private var showImporter   = false
    @State private var importKind     : ImportKind = .logos
    @State private var showExport     = false
    @State private var busy           = false
    @State private var message        : String?
    /// Delete with a confirmation (context menu): what is asked and what happens on "Delete".
    @State private var showConfirm    = false
    @State private var confirmTitle   = ""
    @State private var confirmAction  : (() -> Void)?
    /// New team without a logo (name only).
    @State private var showNewTeam    = false
    @State private var newTeamName    = ""
    @State private var newTeamCity    = ""

    private var fontManager: FontManager { .shared }

    /// Only the teams of the active league.
    private var teams: [Team] { allTeams.filter { $0.leagueID?.uuidString == activeLeague } }

    private var importTypes: [UTType] {
        switch importKind {
            case .logos    : return [.image]
            case .sponsors : return [.image]
            case .icons    : return [.image]
            case .overlays : return [.png]
            case .package  : return [.data]
            case .font     : return [UTType.font] + ["ttf", "otf"].compactMap { UTType(filenameExtension: $0) }
        }
    }

    /// Section header with a chevron; tapping it collapses or expands the section.
    private func header(_ title: String, open: Binding<Bool>) -> some View {
        Button {
            withAnimation { open.wrappedValue.toggle() }
        } label: {
            HStack {
                Text(title)
                Spacer()
                Image(systemName: "chevron.right")
                    .rotationEffect(.degrees(open.wrappedValue ? 90 : 0))
                    .font(.caption.weight(.semibold))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if teamsOpen {
                        ForEach(teams) { team in
                            NavigationLink { TeamEditView(team: team) } label: { TeamRow(team: team) }
                                .contextMenu { deleteButton(team.name) { deleteTeam(team) } }
                        }
                        .onDelete(perform: deleteTeams)
                    }
                } header: { header("Teams (\(teams.count))", open: $teamsOpen) }

                Section {
                    if sponsorsOpen {
                        ForEach(sponsors) { sponsor in
                            NavigationLink { SponsorEditView(sponsor: sponsor) } label: { SponsorRow(sponsor: sponsor) }
                                .contextMenu { deleteButton(sponsor.name) { deleteSponsor(sponsor) } }
                        }
                        .onDelete(perform: deleteSponsors)
                        Menu {
                            Button("From Photos", systemImage: "photo") { startPhotos(.sponsors) }
                            Button("From Files", systemImage: "folder") { startImport(.sponsors) }
                        } label: {
                            Label("Import sponsor logo…", systemImage: "photo.badge.plus")
                        }
                    }
                } header: { header("Sponsors (\(sponsors.count))", open: $sponsorsOpen) }

                Section {
                    if iconsOpen {
                        ForEach(icons) { icon in
                            NavigationLink { IconEditView(icon: icon) } label: { IconRow(icon: icon) }
                                .contextMenu { deleteButton(icon.name) { deleteIcon(icon) } }
                        }
                        .onDelete(perform: deleteIcons)
                        Menu {
                            Button("From Photos", systemImage: "photo") { startPhotos(.icons) }
                            Button("From Files", systemImage: "folder") { startImport(.icons) }
                        } label: {
                            Label("Import icon…", systemImage: "plus.square.on.square")
                        }
                    }
                } header: { header("Icons (\(icons.count))", open: $iconsOpen) }

                Section {
                    if overlaysOpen {
                        ForEach(masks) { mask in
                            NavigationLink { MaskEditView(mask: mask) } label: { MaskRow(mask: mask) }
                                .contextMenu { deleteButton(mask.name) { deleteMask(mask) } }
                        }
                        .onDelete(perform: deleteMasks)
                        Menu {
                            Button("From Photos", systemImage: "photo") { startPhotos(.overlays) }
                            Button("From Files (PNG)", systemImage: "folder") { startImport(.overlays) }
                        } label: {
                            Label("Import overlay…", systemImage: "square.on.square")
                        }
                    }
                } header: { header("Overlays (\(masks.count))", open: $overlaysOpen) }

                if !fontManager.bundledFonts.isEmpty {
                    Section {
                        if builtinOpen {
                            ForEach(fontManager.bundledFonts) { font in
                                Text(font.displayName).font(.custom(font.postScriptName, size: 22))
                            }
                            NavigationLink("Font licenses") { FontLicensesView() }
                        }
                    } header: { header("Built-in fonts", open: $builtinOpen) }
                }

                Section {
                    if fontsOpen {
                        ForEach(fontManager.fonts) { font in
                            Text(font.displayName).font(.custom(font.postScriptName, size: 22))
                                .contextMenu { deleteButton(font.displayName) { fontManager.remove(font) } }
                        }
                        .onDelete { offsets in
                            let list = fontManager.fonts
                            offsets.forEach { fontManager.remove(list[$0]) }
                        }
                        Button("Import font…", systemImage: "textformat") { startImport(.font) }
                    }
                } header: { header("My fonts", open: $fontsOpen) }

                Section {
                    Button("Export…", systemImage: "square.and.arrow.up") { showExport = true }
                    Button("Import…", systemImage: "square.and.arrow.down") { startImport(.package) }
                } header: {
                    Text("Move to another device")
                } footer: {
                    Text("A package holds leagues with teams and layouts, overlays, sponsor logos and your fonts. Send it by AirDrop or iCloud Drive and open it on the other device.")
                }
            }
            .overlay {
                if busy {
                    ProgressView("Importing…")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .navigationTitle("Library")
            .toolbar {
                if onClose != nil {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Done") { onClose?() }
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    LeagueSwitcher { LeagueScope.setCurrent($0) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink { AboutView() } label: { Label("About", systemImage: "info.circle") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("From Photos", systemImage: "photo") { startPhotos(.logos) }
                        Button("From Files", systemImage: "folder") { startImport(.logos) }
                        Divider()
                        Button("New team without logo…", systemImage: "textformat") {
                            newTeamName = ""
                            newTeamCity = ""
                            showNewTeam = true
                        }
                    } label: {
                        Label("Import logos", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showExport) { ExportSheet() }
            .photosPicker(isPresented: $showLogoPhotos, selection: $logoItems, matching: .images)
            .onChange(of: logoItems) { _, items in
                guard !items.isEmpty else { return }
                Task { await importPhotoItems(items, as: photosKind) }
            }
            .alert("New team", isPresented: $showNewTeam) {
                TextField("Team name", text: $newTeamName).autocorrectionDisabled()
                TextField("City (optional)", text: $newTeamCity).autocorrectionDisabled()
                Button("Create") {
                    let name: String = newTeamName.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !name.isEmpty else { return }
                    let city: String = newTeamCity.trimmingCharacters(in: .whitespacesAndNewlines)
                    context.insert(Team(name: name, city: city, logoFileName: ""))
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Without a logo, the name is shown in its place. You can add a logo later.")
            }
            .confirmationDialog("Delete \"\(confirmTitle)\"?", isPresented: $showConfirm, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    confirmAction?()
                    confirmAction = nil
                }
                Button("Cancel", role: .cancel) { confirmAction = nil }
            } message: {
                Text("This cannot be undone.")
            }
            .alert("ScorePost", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
        // One single file importer: several .fileImporter modifiers on one view tree
        // are unreliable in SwiftUI (only one of them presents).
        .fileImporter(isPresented: $showImporter, allowedContentTypes: importTypes, allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            switch importKind {
                case .logos    : Task { await importLogoFiles(urls) }
                case .sponsors : Task { await importSponsorFiles(urls) }
                case .icons    : Task { await importIconFiles(urls) }
                case .overlays : Task { await importMaskFiles(urls) }
                case .package  : if let url = urls.first { TransferInbox.shared.open(url) }
                case .font:
                    for url in urls {
                        do { try fontManager.importFont(from: url) } catch { message = error.localizedDescription }
                    }
            }
        }
    }

    /// "Delete" entry of a context menu: asks first, then runs the action.
    private func deleteButton(_ name: String, action: @escaping () -> Void) -> some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            confirmTitle  = name
            confirmAction = action
            showConfirm   = true
        }
    }

    private func startPhotos(_ kind: ImportKind) {
        photosKind      = kind
        showLogoPhotos  = true
    }

    private func startImport(_ kind: ImportKind) {
        importKind   = kind
        showImporter = true
    }

    // MARK: - Import

    /// The raw file data is loaded (not a UIImage), so a PNG keeps its transparency.
    private func importPhotoItems(_ items: [PhotosPickerItem], as kind: ImportKind) async {
        defer { logoItems = [] }
        var named: [(String, Data)] = []
        var unread = 0
        for (index, item) in items.enumerated() {
            guard let data = try? await item.loadTransferable(type: Data.self) else { unread += 1; continue }
            switch kind {
                case .overlays : named.append(("Overlay \(masks.count + index + 1)", data))
                case .sponsors : named.append(("Sponsor \(sponsors.count + index + 1)", data))
                case .icons    : named.append(("Icon \(icons.count + index + 1)", data))
                default        : named.append(("Team \(teams.count + index + 1)", data))
            }
        }
        switch kind {
            case .overlays : await addMasks(named, unread: unread)
            case .sponsors : await addSponsors(named, unread: unread)
            case .icons    : await addIcons(named, unread: unread)
            default        : await addTeams(named)
        }
    }

    private func importLogoFiles(_ urls: [URL]) async {
        let named: [(String, Data)] = urls.compactMap { url in
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return nil }
            return (prettyName(url.deletingPathExtension().lastPathComponent), data)
        }
        await addTeams(named)
    }

    private func addTeams(_ items: [(String, Data)]) async {
        busy = true
        defer { busy = false }
        var failed = 0
        for (name, data) in items {
            let png = await Task.detached(priority: .userInitiated) {
                LogoProcessor.normalizedPNG(from: data)
            }.value
            if let png, let file = try? LogoStore.shared.save(pngData: png) {
                context.insert(Team(name: name, logoFileName: file))
            } else {
                failed += 1
            }
        }
        if failed > 0 { message = "\(failed) file(s) could not be imported." }
    }

    /// Imports sponsor logos: transparent padding is trimmed, the aspect ratio is kept.
    private func importSponsorFiles(_ urls: [URL]) async {
        var items: [(String, Data)] = []
        var unread = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            let data   = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            if let data { items.append((prettyName(url.deletingPathExtension().lastPathComponent), data)) } else { unread += 1 }
        }
        await addSponsors(items, unread: unread)
    }

    private func addSponsors(_ items: [(String, Data)], unread: Int) async {
        busy = true
        defer { busy = false }
        var failed = unread

        for (name, data) in items {
            let png = await Task.detached(priority: .userInitiated) {
                LogoProcessor.trimmedPNG(from: data)
            }.value
            if let png, let file = try? LogoStore.shared.save(pngData: png) {
                context.insert(Sponsor(name: name, fileName: file))
            } else {
                failed += 1
            }
        }
        if failed > 0 { message = "\(failed) file(s) could not be imported." }
    }

    private func importIconFiles(_ urls: [URL]) async {
        var items: [(String, Data)] = []
        var unread = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            let data   = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            if let data { items.append((prettyName(url.deletingPathExtension().lastPathComponent), data)) } else { unread += 1 }
        }
        await addIcons(items, unread: unread)
    }

    private func addIcons(_ items: [(String, Data)], unread: Int) async {
        busy = true
        defer { busy = false }
        let failed: Int = await IconImporter.add(items, context: context) + unread
        if failed > 0 { message = "\(failed) file(s) could not be imported." }
    }

    private func deleteIcons(at offsets: IndexSet) {
        let list: [IconItem] = icons
        for index in offsets { deleteIcon(list[index]) }
    }

    private func deleteIcon(_ icon: IconItem) {
        IconImporter.delete(icon, context: context)
    }

    private func deleteSponsors(at offsets: IndexSet) {
        let list: [Sponsor] = sponsors
        for index in offsets { deleteSponsor(list[index]) }
    }

    private func deleteSponsor(_ sponsor: Sponsor) {
        LogoStore.shared.delete(sponsor.fileName)
        context.delete(sponsor)
    }

    /// Imports transparent PNG overlays. Format, orientation and content box are detected from the image.
    private func importMaskFiles(_ urls: [URL]) async {
        var items: [(String, Data)] = []
        var unread = 0
        for url in urls {
            let scoped = url.startAccessingSecurityScopedResource()
            let data   = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            if let data { items.append((prettyName(url.deletingPathExtension().lastPathComponent), data)) } else { unread += 1 }
        }
        await addMasks(items, unread: unread)
    }

    /// Photos often hold JPEG or HEIC copies without transparency: those are rejected with a clear message.
    private func addMasks(_ items: [(String, Data)], unread: Int) async {
        busy = true
        defer { busy = false }
        var errors: [String] = unread > 0 ? ["\(unread) file(s) could not be read."] : []

        for (name, data) in items {
            do {
                let result = try await Task.detached(priority: .userInitiated) {
                    try MaskProcessor.process(data: data)
                }.value
                let file = try MaskStore.shared.save(pngData: result.png)
                context.insert(MaskItem(name: name, fileName: file,
                                        format: result.analysis.format,
                                        orientation: result.analysis.orientation,
                                        box: result.analysis.box))
            } catch {
                errors.append("\(name): \(error.localizedDescription)")
            }
        }
        if !errors.isEmpty { message = errors.joined(separator: "\n") }
    }

    private func deleteMasks(at offsets: IndexSet) {
        let list: [MaskItem] = masks
        for index in offsets { deleteMask(list[index]) }
    }

    private func deleteMask(_ mask: MaskItem) {
        MaskStore.shared.delete(mask.fileName)
        context.delete(mask)
    }

    private func prettyName(_ raw: String) -> String {
        raw.replacingOccurrences(of: "_", with: " ")
           .replacingOccurrences(of: "-", with: " ")
           .trimmingCharacters(in: .whitespaces)
    }

    private func deleteTeams(at offsets: IndexSet) {
        let list: [Team] = teams
        for index in offsets { deleteTeam(list[index]) }
    }

    private func deleteTeam(_ team: Team) {
        LogoStore.shared.delete(team.logoFileName)
        GameDayPhotoStore.shared.delete(for: team.id)
        context.delete(team)
    }
}
