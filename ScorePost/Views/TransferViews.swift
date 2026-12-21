//
//  TransferViews.swift
//  ScorePost
//
//  Export and import of packages: the sheet to choose what goes into a package, and the sheet that shows
//  what a received package contains before anything is changed.
//

import SwiftUI
import SwiftData


struct ExportSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: [SortDescriptor(\League.sortOrder), SortDescriptor(\League.createdAt)]) private var leagues: [League]

    @State private var selected : Set<UUID> = []
    @State private var overlays : Bool = true
    @State private var sponsors : Bool = true
    @State private var fonts    : Bool = true
    @State private var started  : Bool = false
    @State private var fileURL  : URL?
    @State private var error    : String?

    private func binding(for id: UUID) -> Binding<Bool> {
        Binding<Bool>(
            get: { selected.contains(id) },
            set: { (on: Bool) in if on { selected.insert(id) } else { selected.remove(id) } }
        )
    }

    private var optionsSignature: String {
        "\(selected.map(\.uuidString).sorted().joined())|\(overlays)|\(sponsors)|\(fonts)"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(leagues) { league in
                        Toggle(league.name, isOn: binding(for: league.id))
                    }
                } header: {
                    Text("Leagues")
                } footer: {
                    Text("With their teams and logos and all layouts: looks, text styles, positions, titles and Game Day setups.")
                }

                Section {
                    Toggle("Overlays", isOn: $overlays)
                    Toggle("Sponsor logos and icons", isOn: $sponsors)
                    Toggle("My fonts", isOn: $fonts)
                } header: {
                    Text("Library")
                } footer: {
                    Text("Only fonts you imported yourself. Make sure their license allows you to copy them to your other devices.")
                }

                Section {
                    if let url = fileURL {
                        ShareLink(item: url) {
                            Label("Share or save the file", systemImage: "square.and.arrow.up")
                        }
                    } else {
                        Button("Create file", systemImage: "shippingbox") { create() }
                            .disabled(selected.isEmpty)
                    }
                } footer: {
                    Text("Photos, scores and the grid setting are not included.")
                }

                if let error {
                    Section { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Export")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
            .onAppear {
                if !started {
                    selected = Set(leagues.map { $0.id })
                    started  = true
                }
            }
            .onChange(of: optionsSignature) { _, _ in fileURL = nil }
        }
    }

    private func create() {
        error = nil
        let options: TransferExportOptions = TransferExportOptions(leagueIDs: selected, overlays: overlays,
                                                                   sponsors: sponsors, fonts: fonts)
        do {
            fileURL = try TransferService.export(options, context: context)
        } catch {
            self.error = error.localizedDescription
        }
    }
}


struct ImportSheet: View {
    let preview: TransferPreview

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var overwrite: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("In this package") {
                    ForEach(preview.manifest.leagues, id: \.id) { league in
                        LabeledContent(league.name, value: "\(league.teams.count) teams")
                    }
                    if !preview.manifest.overlays.isEmpty {
                        LabeledContent("Overlays", value: "\(preview.manifest.overlays.count)")
                    }
                    if !preview.manifest.sponsors.isEmpty {
                        LabeledContent("Sponsor logos", value: "\(preview.manifest.sponsors.count)")
                    }
                    if let icons = preview.manifest.icons, !icons.isEmpty {
                        LabeledContent("Icons", value: "\(icons.count)")
                    }
                    if !preview.manifest.fonts.isEmpty {
                        LabeledContent("Fonts", value: "\(preview.manifest.fonts.count)")
                    }
                }

                Section {
                    Picker("Items that exist already", selection: $overwrite) {
                        Text("Keep mine").tag(false)
                        Text("Overwrite with the imported ones").tag(true)
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                } header: {
                    Text("If an item exists already")
                } footer: {
                    Text(overwrite
                         ? "Teams, overlays, sponsors, fonts and the layouts of leagues with the same identity are replaced."
                         : "Only new items are added. Layouts of leagues you already have stay as they are.")
                }

                Section {
                    Button("Import", systemImage: "square.and.arrow.down") { run() }
                }
            }
            .navigationTitle("Import")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private func run() {
        let report: String = TransferService.apply(preview, overwrite: overwrite, context: context)
        dismiss()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            TransferInbox.shared.message = report
        }
    }
}
