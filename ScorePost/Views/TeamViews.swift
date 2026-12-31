//
//  TeamViews.swift
//  ScorePost
//

import SwiftUI
import SwiftData
import PhotosUI


struct TeamRow: View {
    let name         : String
    let city         : String
    let logoFileName : String

    init(team: Team) {
        self.name         = team.name
        self.city         = team.city
        self.logoFileName = team.logoFileName
    }

    var body: some View {
        HStack(spacing: 12) {
            if let image = LogoStore.shared.image(named: logoFileName) {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 44, height: 44)
            } else {
                Image(systemName: "shield").frame(width: 44, height: 44)
            }
            VStack(alignment: .leading) {
                Text(name)
                if !city.isEmpty { Text(city).font(.caption).foregroundStyle(.secondary) }
            }
        }
    }
}


struct TeamPickerSheet: View {
    let side   : TeamSide
    let onPick : (TeamRef?) -> Void

    @Query(sort: \Team.name) private var allTeams: [Team]
    @AppStorage(LeagueScope.activeKey) private var activeLeague = ""
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""

    /// Only the teams of the active league.
    private var teams: [Team] { allTeams.filter { $0.leagueID?.uuidString == activeLeague } }

    private var filtered: [Team] {
        search.isEmpty ? teams : teams.filter {
            $0.name.localizedCaseInsensitiveContains(search) || $0.city.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Button("No team") { onPick(nil); dismiss() }
                ForEach(filtered) { team in
                    Button { onPick(TeamRef(team)); dismiss() } label: { TeamRow(team: team) }
                        .buttonStyle(.plain)
                }
            }
            .overlay {
                if teams.isEmpty {
                    ContentUnavailableView("No teams yet", systemImage: "shield",
                                           description: Text("Import logos or add a team in the Library (Settings)."))
                }
            }
            .searchable(text: $search)
            .navigationTitle(side.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}


struct TeamEditView: View {
    @Bindable var team: Team
    @Query(sort: [SortDescriptor(\League.sortOrder), SortDescriptor(\League.createdAt)]) private var leagues: [League]

    @State private var logoItem    : PhotosPickerItem?
    @State private var showPhotos  = false
    @State private var showFiles   = false
    @State private var logoMessage : String?

    private var hasLogo: Bool { LogoStore.shared.image(named: team.logoFileName) != nil }

    var body: some View {
        Form {
            Section {
                if let image = LogoStore.shared.image(named: team.logoFileName) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 160)
                } else {
                    Text("No logo: the name is shown instead.").font(.footnote).foregroundStyle(.secondary)
                }
                Menu {
                    Button("From Photos", systemImage: "photo") { showPhotos = true }
                    Button("From Files", systemImage: "folder") { showFiles = true }
                } label: {
                    Label(hasLogo ? "Change logo…" : "Add logo…", systemImage: "photo.badge.plus")
                }
                if hasLogo {
                    Button("Remove logo", systemImage: "trash", role: .destructive) {
                        LogoStore.shared.delete(team.logoFileName)
                        team.logoFileName = ""
                    }
                }
            }
            Section("Details") {
                TextField("Team name", text: $team.name)
                    .autocorrectionDisabled()
                TextField("City (shown next to the score)", text: $team.city)
                    .autocorrectionDisabled()
            }
            if leagues.count > 1 {
                Section("League") {
                    Picker("League", selection: $team.leagueID) {
                        ForEach(leagues) { league in
                            Text(league.name).tag(Optional(league.id))
                        }
                    }
                }
            }
        }
        .navigationTitle(team.name)
        .navigationBarTitleDisplayMode(.inline)
        .photosPicker(isPresented: $showPhotos, selection: $logoItem, matching: .images)
        .onChange(of: logoItem) { _, item in
            guard let item else { return }
            Task {
                defer { logoItem = nil }
                if let data = try? await item.loadTransferable(type: Data.self) { await setLogo(data) }
            }
        }
        .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            let scoped: Bool = url.startAccessingSecurityScopedResource()
            let data: Data? = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            if let data { Task { await setLogo(data) } }
        }
        .alert("ScorePost", isPresented: Binding(get: { logoMessage != nil }, set: { if !$0 { logoMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(logoMessage ?? "")
        }
    }

    /// Normalizes the image like an imported logo and replaces the current one.
    private func setLogo(_ data: Data) async {
        let png: Data? = await Task.detached(priority: .userInitiated) { LogoProcessor.normalizedPNG(from: data) }.value
        guard let png, let file = try? LogoStore.shared.save(pngData: png) else {
            logoMessage = "The image could not be used."
            return
        }
        LogoStore.shared.delete(team.logoFileName)
        team.logoFileName = file
    }
}
