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
    private enum ImportKind { case logos, font, overlays }

    @Environment(\.modelContext) private var context
    @Query(sort: \Team.name) private var allTeams: [Team]
    @Query(sort: \MaskItem.name) private var masks: [MaskItem]
    @AppStorage(LeagueScope.activeKey) private var activeLeague = ""

    @State private var logoItems      : [PhotosPickerItem] = []
    @State private var showLogoPhotos = false
    @State private var showImporter   = false
    @State private var importKind     : ImportKind = .logos
    @State private var busy           = false
    @State private var message        : String?

    private var fontManager: FontManager { .shared }

    /// Only the teams of the active league.
    private var teams: [Team] { allTeams.filter { $0.leagueID?.uuidString == activeLeague } }

    private var importTypes: [UTType] {
        switch importKind {
            case .logos    : return [.image]
            case .overlays : return [.png]
            case .font     : return [UTType.font] + ["ttf", "otf"].compactMap { UTType(filenameExtension: $0) }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Teams (\(teams.count))") {
                    ForEach(teams) { team in
                        NavigationLink { TeamEditView(team: team) } label: { TeamRow(team: team) }
                    }
                    .onDelete(perform: deleteTeams)
                }

                Section("Overlays (\(masks.count))") {
                    ForEach(masks) { mask in
                        NavigationLink { MaskEditView(mask: mask) } label: { MaskRow(mask: mask) }
                    }
                    .onDelete(perform: deleteMasks)
                    Button("Import overlay (PNG)…", systemImage: "square.on.square") { startImport(.overlays) }
                }

                if !fontManager.bundledFonts.isEmpty {
                    Section("Built-in fonts") {
                        ForEach(fontManager.bundledFonts) { font in
                            Text(font.displayName).font(.custom(font.postScriptName, size: 22))
                        }
                        NavigationLink("Font licenses") { FontLicensesView() }
                    }
                }

                Section("My fonts") {
                    ForEach(fontManager.fonts) { font in
                        Text(font.displayName).font(.custom(font.postScriptName, size: 22))
                    }
                    .onDelete { offsets in
                        let list = fontManager.fonts
                        offsets.forEach { fontManager.remove(list[$0]) }
                    }
                    Button("Import font…", systemImage: "textformat") { startImport(.font) }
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
                ToolbarItem(placement: .topBarLeading) {
                    LeagueSwitcher { LeagueScope.setCurrent($0) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("From Photos", systemImage: "photo") { showLogoPhotos = true }
                        Button("From Files", systemImage: "folder") { startImport(.logos) }
                    } label: {
                        Label("Import logos", systemImage: "plus")
                    }
                }
            }
            .photosPicker(isPresented: $showLogoPhotos, selection: $logoItems, matching: .images)
            .onChange(of: logoItems) { _, items in
                guard !items.isEmpty else { return }
                Task { await importPhotoItems(items) }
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
                case .overlays : Task { await importMaskFiles(urls) }
                case .font:
                    for url in urls {
                        do { try fontManager.importFont(from: url) } catch { message = error.localizedDescription }
                    }
            }
        }
    }

    private func startImport(_ kind: ImportKind) {
        importKind   = kind
        showImporter = true
    }

    // MARK: - Import

    private func importPhotoItems(_ items: [PhotosPickerItem]) async {
        defer { logoItems = [] }
        var named: [(String, Data)] = []
        for (index, item) in items.enumerated() {
            if let data = try? await item.loadTransferable(type: Data.self) {
                named.append(("Team \(teams.count + index + 1)", data))
            }
        }
        await addTeams(named)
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

    /// Imports transparent PNG overlays. Format, orientation and content box are detected from the image.
    private func importMaskFiles(_ urls: [URL]) async {
        busy = true
        defer { busy = false }
        var errors: [String] = []

        for url in urls {
            let name   = prettyName(url.deletingPathExtension().lastPathComponent)
            let scoped = url.startAccessingSecurityScopedResource()
            let data   = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            guard let data else { errors.append("\(name): could not be read."); continue }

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
        for index in offsets {
            MaskStore.shared.delete(masks[index].fileName)
            context.delete(masks[index])
        }
    }

    private func prettyName(_ raw: String) -> String {
        raw.replacingOccurrences(of: "_", with: " ")
           .replacingOccurrences(of: "-", with: " ")
           .trimmingCharacters(in: .whitespaces)
    }

    private func deleteTeams(at offsets: IndexSet) {
        for index in offsets {
            LogoStore.shared.delete(teams[index].logoFileName)
            GameDayPhotoStore.shared.delete(for: teams[index].id)
            context.delete(teams[index])
        }
    }
}
