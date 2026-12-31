//
//  RootView.swift
//  ScorePost
//
//  The editor is the app. The Library (teams, logos, sponsors, overlays, icons, fonts, export and import) is only needed
//  when a setup is created, so it is not a tab on the screen but opens from the Settings of the editor.
//  It still is a tab of a TabView with the tab bar hidden, so everything that depends on the editor appearing again
//  (reloading teams, overlays and sponsors) works as before.
//

import SwiftUI


struct RootView: View {
    private enum RootTab { case create, library }

    @State private var tab: RootTab = .create

    var body: some View {
        @Bindable var inbox: TransferInbox = TransferInbox.shared

        TabView(selection: $tab) {
            EditorView(openLibrary: { tab = .library })
                .toolbar(.hidden, for: .tabBar)
                .tag(RootTab.create)
            LibraryView(onClose: { tab = .create })
                .toolbar(.hidden, for: .tabBar)
                .tag(RootTab.library)
        }
        // A package arrives from Files, AirDrop or "Open in ScorePost", or from the Import button of the Library
        .onOpenURL { (url: URL) in inbox.open(url) }
        .sheet(item: $inbox.preview) { (preview: TransferPreview) in
            ImportSheet(preview: preview)
        }
        .alert("ScorePost", isPresented: Binding<Bool>(get: { inbox.message != nil },
                                                       set: { if !$0 { inbox.message = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(inbox.message ?? "")
        }
    }
}
