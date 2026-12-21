//
//  AboutView.swift
//  ScorePost
//
//  App icon, name and version, a short privacy note and the licenses.
//

import SwiftUI


struct AboutView: View {
    @State private var showIntro: Bool = false

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    /// The app icon from the bundle (nil if it cannot be found; a symbol is shown then).
    private var icon: UIImage? {
        guard let icons   = Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any],
              let primary = icons["CFBundlePrimaryIcon"] as? [String: Any],
              let files   = primary["CFBundleIconFiles"] as? [String],
              let name    = files.last else { return nil }
        return UIImage(named: name)
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Group {
                        if let icon {
                            Image(uiImage: icon).resizable().scaledToFit()
                        } else {
                            Image(systemName: "scoreboard").resizable().scaledToFit().padding(24)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(width: 96, height: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))

                    Text("ScorePost").font(.title2.weight(.semibold))
                    Text(version).font(.footnote).foregroundStyle(.secondary)
                    Text("Score images for team photographers.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }

            Section("Help") {
                Button("Show the quick tour", systemImage: "questionmark.circle") { showIntro = true }
            }

            Section("Privacy") {
                Text("No account, no ads, no tracking. Your photos and logos stay on your device. ScorePost only adds finished images to your photo library and sees only the photos you pick.")
                    .font(.footnote)
            }

            Section("Licenses") {
                Text("ScorePost is open source under the Apache License 2.0.")
                    .font(.footnote)
                NavigationLink("Font licenses") { FontLicensesView() }
                Text("Team logos, sponsor logos and overlays belong to their owners. Add only what you are allowed to use.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showIntro) { IntroView() }
    }
}
