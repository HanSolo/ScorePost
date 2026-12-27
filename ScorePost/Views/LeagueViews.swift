//
//  LeagueViews.swift
//  ScorePost
//
//  League switcher (a menu for the navigation bar), the sheet to create, edit and delete a league,
//  and the league icon. A league without an image gets a monogram (its initials in a circle).
//

import SwiftUI
import SwiftData
import PhotosUI


/// Icon of a league: the imported image, or the initials of its name.
struct LeagueIcon: View {
    let name         : String
    let iconFileName : String
    var size         : CGFloat = 24

    private var initials: String {
        let words = name.split(separator: " ").filter { !$0.isEmpty }
        if words.count >= 2 { return (String(words[0].prefix(1)) + String(words[1].prefix(1))).uppercased() }
        return String(name.trimmingCharacters(in: .whitespaces).prefix(2)).uppercased()
    }

    var body: some View {
        if let image = LogoStore.shared.image(named: iconFileName) {
            Image(uiImage: image).resizable().scaledToFit().frame(width: size, height: size)
        } else {
            ZStack {
                Circle().fill(Color.accentColor.opacity(0.18))
                Text(initials.isEmpty ? "?" : initials)
                    .font(.system(size: size * 0.42, weight: .bold))
                    .foregroundStyle(Color.accentColor)
            }
            .frame(width: size, height: size)
        }
    }
}


private enum LeagueSheet: String, Identifiable {
    case new, edit
    var id: String { rawValue }
}


/// Menu showing the active league. Choosing another league calls `onSelect` with its id.
struct LeagueSwitcher: View {
    let onSelect: (UUID) -> Void
    /// Only the icon and the arrow (no name), for a narrow navigation bar.
    var iconOnly: Bool = false

    @Query(sort: [SortDescriptor(\League.sortOrder), SortDescriptor(\League.createdAt)]) private var leagues: [League]
    @AppStorage(LeagueScope.activeKey) private var activeLeague = ""
    @State private var sheet: LeagueSheet?

    private var active: League? { leagues.first { $0.id.uuidString == activeLeague } }

    @ViewBuilder
    private var menuContent: some View {
        ForEach(leagues) { league in
            Button {
                onSelect(league.id)
            } label: {
                if league.id.uuidString == activeLeague {
                    Label(league.name, systemImage: "checkmark")
                } else {
                    Text(league.name)
                }
            }
        }
        Divider()
        Button("New league…", systemImage: "plus") { sheet = .new }
        if active != nil {
            Button("Edit this league…", systemImage: "pencil") { sheet = .edit }
        }
    }

    /// The iPad app running on a Mac: a Menu with a custom label is stretched across the whole toolbar there and
    /// shows only the icon, so it gets a plain titled menu (a normal pop-up button) of fixed size.
    private var isIPadAppOnMac: Bool { ProcessInfo.processInfo.isiOSAppOnMac }

    var body: some View {
        Group {
            if isIPadAppOnMac {
                Menu(active?.name ?? "League") { menuContent }
                    .fixedSize()
            } else {
                Menu {
                    menuContent
                } label: {
                    HStack(spacing: 6) {
                        LeagueIcon(name: active?.name ?? "", iconFileName: active?.iconFileName ?? "", size: 24)
                        if !iconOnly { Text(active?.name ?? "League").lineLimit(1) }
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                }
                .fixedSize()
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
                case .new  : LeagueEditSheet(league: nil, leagues: leagues, onSelect: onSelect)
                case .edit : LeagueEditSheet(league: active, leagues: leagues, onSelect: onSelect)
            }
        }
    }
}


/// Creates a league (league == nil) or edits the given one: name, icon, and deleting it.
struct LeagueEditSheet: View {
    let league   : League?
    let leagues  : [League]
    let onSelect : (UUID) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var allTeams: [Team]

    @State private var name          : String
    @State private var iconFile      : String
    @State private var photoItem     : PhotosPickerItem?
    @State private var busy          = false
    @State private var confirmDelete = false
    private let originalIcon         : String
    /// Copy of the id: the body must not touch a league that was just deleted.
    private let leagueID             : UUID?

    init(league: League?, leagues: [League], onSelect: @escaping (UUID) -> Void) {
        self.league   = league
        self.leagues  = leagues
        self.onSelect = onSelect
        _name         = State(initialValue: league?.name ?? "")
        _iconFile     = State(initialValue: league?.iconFileName ?? "")
        originalIcon  = league?.iconFileName ?? ""
        leagueID      = league?.id
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var teamCount: Int {
        guard let leagueID else { return 0 }
        return allTeams.filter { $0.leagueID == leagueID }.count
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Name") {
                    TextField("e.g. NBA, WNBA, Volleyball", text: $name)
                        .autocorrectionDisabled()
                }

                Section("Icon") {
                    HStack(spacing: 16) {
                        LeagueIcon(name: trimmedName, iconFileName: iconFile, size: 56)
                        VStack(alignment: .leading, spacing: 8) {
                            PhotosPicker(selection: $photoItem, matching: .images) {
                                Label("Choose image…", systemImage: "photo")
                            }
                            if !iconFile.isEmpty {
                                Button("Use initials instead", role: .destructive) { discardNewIcon(); iconFile = "" }
                            }
                        }
                    }
                    Text("Without an image the initials of the name are shown.")
                        .font(.caption).foregroundStyle(.secondary)
                }

                if league != nil, leagues.count > 1 {
                    Section {
                        Button("Delete league…", role: .destructive) { confirmDelete = true }
                    }
                }
            }
            .overlay { if busy { ProgressView().padding().background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12)) } }
            .navigationTitle(league == nil ? "New league" : "Edit league")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { cancel() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(trimmedName.isEmpty || busy) }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await loadIcon(item) }
            }
            .alert("Delete this league?", isPresented: $confirmDelete) {
                Button("Delete", role: .destructive) { deleteLeague() }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Its \(teamCount) team(s), photos and settings are removed. This cannot be undone.")
            }
        }
        .interactiveDismissDisabled(busy)
    }

    // MARK: - Icon

    private func loadIcon(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        busy = true
        defer { busy = false }
        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let png = await Task.detached(priority: .userInitiated) {
            LogoProcessor.normalizedPNG(from: data)
        }.value
        guard let png, let file = try? LogoStore.shared.save(pngData: png) else { return }
        discardNewIcon()
        iconFile = file
    }

    /// Deletes an icon file that was chosen in this sheet but not saved yet.
    private func discardNewIcon() {
        if iconFile != originalIcon { LogoStore.shared.delete(iconFile) }
    }

    // MARK: - Actions

    private func cancel() {
        discardNewIcon()
        dismiss()
    }

    private func save() {
        if let league {
            league.name = trimmedName
            if league.iconFileName != iconFile {
                LogoStore.shared.delete(league.iconFileName)
                league.iconFileName = iconFile
            }
        } else {
            let order = (leagues.map(\.sortOrder).max() ?? -1) + 1
            let new   = League(name: trimmedName, iconFileName: iconFile, sortOrder: order)
            context.insert(new)
            onSelect(new.id)
        }
        dismiss()
    }

    /// Leaves the league first (so nothing is written to its settings any more), then removes its teams,
    /// photos, settings and icon.
    private func deleteLeague() {
        guard let league, let next = leagues.first(where: { $0.id != league.id }) else { return }
        let id   = league.id
        let icon = league.iconFileName

        onSelect(next.id)

        for team in allTeams where team.leagueID == id {
            LogoStore.shared.delete(team.logoFileName)
            GameDayPhotoStore.shared.delete(for: team.id)
            context.delete(team)
        }
        LogoStore.shared.delete(icon)
        LeagueScope.removeStorage(of: id)
        context.delete(league)
        dismiss()
    }
}
