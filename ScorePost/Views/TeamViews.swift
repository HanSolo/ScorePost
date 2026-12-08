//
//  TeamViews.swift
//  ScorePost
//

import SwiftUI
import SwiftData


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
                                           description: Text("Import logos in the Library tab."))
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

    var body: some View {
        Form {
            Section {
                if let image = LogoStore.shared.image(named: team.logoFileName) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 160)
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
    }
}
