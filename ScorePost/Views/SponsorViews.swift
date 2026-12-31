//
//  SponsorViews.swift
//  ScorePost
//
//  Sponsor logos: a row for lists, the sheet to choose the sponsor of a post (the library itself is
//  managed in the Library tab) and the detail view to rename one.
//

import SwiftUI
import SwiftData


struct SponsorRow: View {
    let name     : String
    let fileName : String

    init(sponsor: Sponsor) {
        self.name     = sponsor.name
        self.fileName = sponsor.fileName
    }

    var body: some View {
        HStack(spacing: 12) {
            if let image = LogoStore.shared.image(named: fileName) {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 64, height: 44)
            } else {
                Image(systemName: "photo").frame(width: 64, height: 44)
            }
            Text(name).lineLimit(1)
        }
    }
}


/// Choose the sponsor of the current post, or none.
struct SponsorPickerSheet: View {
    let current : UUID?
    let onPick  : (UUID?) -> Void

    @Query(sort: \Sponsor.name) private var sponsors: [Sponsor]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Button { onPick(nil); dismiss() } label: {
                    HStack {
                        Text("No sponsor")
                        Spacer()
                        if current == nil { Image(systemName: "checkmark") }
                    }
                }
                .buttonStyle(.plain)

                ForEach(sponsors) { sponsor in
                    Button { onPick(sponsor.id); dismiss() } label: {
                        HStack {
                            SponsorRow(sponsor: sponsor)
                            Spacer()
                            if current == sponsor.id { Image(systemName: "checkmark") }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .overlay {
                if sponsors.isEmpty {
                    ContentUnavailableView("No sponsors yet", systemImage: "photo",
                                           description: Text("Import sponsor logos in the Library (Settings)."))
                        .allowsHitTesting(false)
                }
            }
            .navigationTitle("Sponsor")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}


struct SponsorEditView: View {
    @Bindable var sponsor: Sponsor

    var body: some View {
        Form {
            Section {
                if let image = LogoStore.shared.image(named: sponsor.fileName) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 160)
                }
            }
            Section("Details") {
                TextField("Sponsor name", text: $sponsor.name)
                    .autocorrectionDisabled()
            }
        }
        .navigationTitle(sponsor.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}
