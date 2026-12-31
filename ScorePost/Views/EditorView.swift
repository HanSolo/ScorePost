//
//  EditorView.swift
//  ScorePost
//

import SwiftUI
import SwiftData
import PhotosUI


enum TeamSide: String, Identifiable {
    case home, away
    var id: String { rawValue }
    var title: String { self == .home ? "Home team" : "Opponent" }
}


/// One sheet at a time (several .sheet modifiers on one view are unreliable in SwiftUI).
enum EditorSheet: Identifiable {
    case team(TeamSide)
    case mask
    case sponsor
    case sponsor2
    case files
    case settings

    var id: String {
        switch self {
            case .team(let side) : return "team-\(side.rawValue)"
            case .mask           : return "mask"
            case .sponsor        : return "sponsor"
            case .sponsor2       : return "sponsor2"
            case .files          : return "files"
            case .settings       : return "settings"
        }
    }
}


struct EditorView: View {
    @Query(sort: \MaskItem.name) private var masks: [MaskItem]
    @Query(sort: \Sponsor.name) private var sponsors: [Sponsor]
    @Query(sort: \Team.name) private var allTeams: [Team]
    @AppStorage(LeagueScope.activeKey) private var activeLeague = ""

    @State private var project      = EditorProject()
    @State private var photoItem    : PhotosPickerItem?
    @State private var sheet        : EditorSheet?
    @State private var showSafeZone = false
    @State private var saving       = false
    @State private var message      : String?
    @AppStorage("exportAsJPEG") private var exportAsJPEG = false
    /// false: "Quick" (photo, teams, score, save). true: "Design" (all tools).
    @AppStorage("ScorePost.designMode") private var designMode = false
    @Environment(\.horizontalSizeClass) private var sizeClass
    /// Opens the Library (it is reached from the Settings).
    var openLibrary: () -> Void = {}

    /// Quick / Design switch.
    private var modePicker: some View {
        Picker("Mode", selection: $designMode) {
            Text("Quick").tag(false)
            Text("Design").tag(true)
        }
        .pickerStyle(.segmented)
        .frame(width: sizeClass == .compact ? 160 : 190)
    }
    /// The tour for new users: shown once.
    @AppStorage("ScorePost.introSeen") private var introSeen = false
    @State private var showIntro = false

    /// Only the teams of the active league.
    private var teams: [Team] { allTeams.filter { $0.leagueID?.uuidString == activeLeague } }

    private func switchLeague(to id: UUID) {
        project.switchLeague(to: id, teams: allTeams.filter { $0.leagueID == id })
    }

    /// The league can also be changed in the Library tab: follow it when this tab shows up again.
    private func syncLeague() {
        guard let id = UUID(uuidString: activeLeague), id != project.leagueID else { return }
        switchLeague(to: id)
    }

    private var templateBinding: Binding<UUID> {
        Binding(get: { project.template.id },
                set: { id in
                    if let template = TemplateStore.shared.templates.first(where: { $0.id == id }) {
                        project.select(template: template)
                    }
                })
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Template", selection: templateBinding) {
                    ForEach(TemplateStore.shared.templates) { Text($0.name).tag($0.id) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.bottom, 8)

                PreviewArea(project: project, showSafeZone: showSafeZone)
                    .id(project.leagueID)          // a league switch rebuilds the preview from scratch
                    .padding(.horizontal, 8)
                    .sheet(isPresented: $showIntro, onDismiss: { introSeen = true }) { IntroView() }

                if project.textEditing {
                    SelectionBar(project: project)
                }

                Divider()

                ControlsPanel(project: project,
                              photoItem: $photoItem,
                              pickTeam: { sheet = .team($0) },
                              pickMask: { sheet = .mask },
                              pickSponsor: { sheet = .sponsor },
                              pickSponsor2: { sheet = .sponsor2 },
                              pickFile: { sheet = .files },
                              designMode: designMode,
                              onSave: { Task { await save() } },
                              saving: saving)
                .id(project.leagueID)
            }
            .navigationTitle("ScorePost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // iPhone: the mode switch sits in the middle and Save is in the bottom tool bar (iPad too).
                // iPad: the tab bar is in the middle, so the mode switch sits at the right.
                // Items that do not apply are left out completely (an empty item shows as an empty bubble).
                if sizeClass == .compact {
                    ToolbarItem(placement: .principal) { modePicker }
                }
                ToolbarItem(placement: .topBarLeading) {
                    LeagueSwitcher(onSelect: { switchLeague(to: $0) }, iconOnly: sizeClass == .compact)
                }
                if sizeClass != .compact {
                    ToolbarItem(placement: .topBarTrailing) { modePicker }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { sheet = .settings } label: { Image(systemName: "gearshape") }
                        .accessibilityLabel("Settings")
                }
            }
            .sheet(item: $sheet) { sheet in
                switch sheet {
                    case .team(let side):
                        TeamPickerSheet(side: side) { team in
                            if side == .home { project.selectHomeTeam(team) } else { project.selectAwayTeam(team) }
                        }
                    case .mask:
                        MaskPickerSheet(current: project.maskChoice) { choice in
                            project.selectMask(choice)
                        }
                    case .sponsor:
                        SponsorPickerSheet(current: project.sponsorID) { project.sponsorID = $0 }
                    case .sponsor2:
                        SponsorPickerSheet(current: project.sponsor2ID) { project.sponsor2ID = $0 }
                    case .settings:
                        SettingsSheet(showSafeZone: $showSafeZone, exportAsJPEG: $exportAsJPEG, openLibrary: openLibrary)
                    case .files:
                        PhotoBrowserSheet { url in
                            Task { await loadPhoto(url: url) }
                        }
                }
            }
            // Overlays can be renamed, resized or deleted in the Library: pick up the changes.
            .onAppear {
                if !introSeen { showIntro = true }
                syncLeague()
                project.refreshSponsors(sponsors)
                project.refreshMasks(masks)
                project.restoreTeams(teams)
                project.refreshTeams(teams)
            }
            .onChange(of: activeLeague) { _, _ in syncLeague() }
            .onChange(of: teams.map(\.id)) { _, _ in project.restoreTeams(teams) }
            .onChange(of: teams.map { "\($0.id)|\($0.name)|\($0.city)|\($0.logoFileName)" }) { _, _ in
                project.refreshTeams(teams)
            }
            .onChange(of: masks.map(\.id)) { _, _ in project.refreshMasks(masks) }
            .onChange(of: sponsors.map { "\($0.id)\($0.fileName)" }) { _, _ in project.refreshSponsors(sponsors) }
            .onChange(of: showSafeZone) { _, new in project.safeZoneOn = new }
            .onChange(of: project.denoiseToken) { _, _ in project.refreshDenoise() }
            .onAppear { project.refreshDenoise() }
            // After an import the stored layouts may have changed: load them again
            .onReceive(NotificationCenter.default.publisher(for: TransferService.importedNotification)) { _ in
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(300))
                    if let id = LeagueScope.current {
                        project.switchLeague(to: id, teams: allTeams.filter { $0.leagueID == id }, force: true)
                        project.refreshSponsors(sponsors)
                        project.refreshMasks(masks)
                    }
                    LeagueScope.storageFrozen = false
                }
            }
            .onChange(of: photoItem) { _, item in
                guard let item else { return }
                Task { await loadPhoto(item) }
            }
            .alert("ScorePost", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func loadPhoto(_ item: PhotosPickerItem) async {
        defer { photoItem = nil }
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            message = "The photo could not be loaded."
            return
        }
        // 3200 px is plenty for a 1080 px export and still allows 8x zoom into a crop.
        let image = await Task.detached(priority: .userInitiated) {
            ImageLoader.downsampled(data: data, maxPixel: 3200)
        }.value
        let iso: Int? = PhotoFiles.iso(data: data)
        if let image { project.setPhoto(image, iso: iso) } else { message = "The photo could not be decoded." }
    }

    /// A photo from the Files app or a camera folder (JPEG, HEIC, PNG or RAW).
    private func loadPhoto(url: URL) async {
        let image: UIImage? = await Task.detached(priority: .userInitiated) {
            PhotoFiles.load(url: url, maxPixel: 3200)
        }.value
        let iso: Int? = PhotoFiles.iso(url: url)
        if let image {
            project.setPhoto(image, iso: iso)
        } else {
            message = "The photo could not be loaded. RAW files from a very new camera may need a newer iOS version."
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        guard let image = ExportRenderer.render(project) else {
            message = "Rendering failed."
            return
        }
        do {
            try await PhotoSaver.save(image, asJPEG: exportAsJPEG)
            let w = image.cgImage?.width  ?? 0
            let h = image.cgImage?.height ?? 0
            message = "Saved to Photos (\(w)×\(h))."
        } catch {
            message = error.localizedDescription
        }
    }
}
