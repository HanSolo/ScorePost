//
//  RootView.swift
//  ScorePost
//

import SwiftUI


struct RootView: View {
    var body: some View {
        @Bindable var inbox: TransferInbox = TransferInbox.shared

        TabView {
            EditorView()
                .tabItem { Label("Create", systemImage: "square.and.pencil") }
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical") }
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
