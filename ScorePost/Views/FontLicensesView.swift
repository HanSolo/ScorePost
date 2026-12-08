//
//  FontLicensesView.swift
//  ScorePost
//
//  Shows the licenses of the fonts built into the app (Resources/FontLicenses.txt).
//

import SwiftUI


struct FontLicensesView: View {
    private var text: String {
        guard let url = Bundle.main.url(forResource: "FontLicenses", withExtension: "txt"),
              let content = try? String(contentsOf: url, encoding: .utf8) else {
            return "The license text is missing from this build."
        }
        return content
    }

    var body: some View {
        ScrollView {
            Text(text)
                .font(.footnote.monospaced())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .textSelection(.enabled)
        }
        .navigationTitle("Font licenses")
        .navigationBarTitleDisplayMode(.inline)
    }
}
