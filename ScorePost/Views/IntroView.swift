//
//  IntroView.swift
//  ScorePost
//
//  The short tour for new users. Shown once on the first start, and again from About > Help.
//

import SwiftUI


struct IntroView: View {
    @Environment(\.dismiss) private var dismiss

    private struct Step: Identifiable {
        let symbol : String
        let title  : String
        let text   : String
        var id: String { title }
    }

    private let steps: [Step] = [
        Step(symbol: "books.vertical", title: "1. Add your teams",
             text: "In the Library (gear icon, Settings), import the team logos (from Photos or Files). Sponsors, overlays and icons live there too."),
        Step(symbol: "photo", title: "2. Photo, teams and score",
             text: "In Quick mode, choose a photo (also RAW from your camera folder), pick the two teams in Match and type the score. Drag the preview to move the photo, pinch to zoom."),
        Step(symbol: "paintpalette", title: "3. Set the look once",
             text: "Switch to Design at the top. There you arrange the logos and texts, choose fonts and colors, and on Game Day tap a text in the preview to style it. The look is saved for the team."),
        Step(symbol: "square.and.arrow.down", title: "4. Save and post",
             text: "Tap the save button at the top right. The image goes to your photo library, ready to post. During a game you only need Quick mode.")
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(steps) { (step: Step) in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: step.symbol)
                                .font(.title2)
                                .frame(width: 34)
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(step.title).font(.headline)
                                Text(step.text).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } header: {
                    Text("How ScorePost works")
                } footer: {
                    Text("You can open this tour again in the Library (gear icon, Settings) under About.")
                }
            }
            .navigationTitle("Welcome")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Got it") { dismiss() } }
            }
        }
    }
}
