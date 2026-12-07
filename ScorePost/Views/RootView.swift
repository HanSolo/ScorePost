//
//  RootView.swift
//  ScorePost
//

import SwiftUI


struct RootView: View {
    var body: some View {
        TabView {
            EditorView()
                .tabItem { Label("Create", systemImage: "square.and.pencil") }
            LibraryView()
                .tabItem { Label("Library", systemImage: "books.vertical") }
        }
    }
}
