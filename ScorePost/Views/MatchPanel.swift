//
//  MatchPanel.swift
//  ScorePost
//
//  The "Match" tab: everything that changes from game to game. Teams, scores (big buttons), the texts of the
//  post, the date and the address. In Design mode it also has the switches that show or hide the parts of the post.
//

import SwiftUI


extension ControlsPanel {

    var matchPanel: some View {
        let kind: TemplateKind = project.template.kind
        return VStack(alignment: .leading, spacing: 16) {
            if kind != .player { teamsRow }

            if kind == .player {
                titleField
                playerFields
            } else if kind == .gameDay {
                titleField
                gameDayFields
            } else {
                scoresRow
                titleField
                if kind == .halftime {
                    Button { project.continueAsFinal() } label: {
                        Label("Continue as Final", systemImage: "arrow.right.circle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }
            }

            if designMode { showSection }
        }
    }

    // MARK: Teams

    var teamsRow: some View {
        let swappable: Bool = project.template.kind == .halftime || project.template.kind == .final
        return HStack(spacing: 8) {
            teamButton(.home, project.homeTeam)
            if swappable {
                Button { project.swapTeams() } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.body.weight(.semibold))
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.bordered)
                .accessibilityLabel("Swap home and away")
            }
            teamButton(.away, project.awayTeam)
        }
    }

    // MARK: Scores (halftime, final)

    var scoresRow: some View {
        HStack(alignment: .top, spacing: 12) {
            scoreColumn(project.homeTeam?.city.isEmpty == false ? project.homeTeam!.city : "Home", value: $project.homeScore)
            Text(":").font(.largeTitle.weight(.semibold)).padding(.top, 28)
            scoreColumn(project.awayTeam?.city.isEmpty == false ? project.awayTeam!.city : "Opponent", value: $project.awayScore)
        }
        .frame(maxWidth: .infinity)
    }

    /// One score: a big number you can type, with large minus and plus buttons.
    func scoreColumn(_ label: String, value: Binding<Int>) -> some View {
        VStack(spacing: 6) {
            Text(label).font(.caption).lineLimit(1)
            HStack(spacing: 10) {
                Button {
                    value.wrappedValue = max(0, value.wrappedValue - 1)
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "minus.circle.fill").font(.system(size: 34))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel("Minus one")

                TextField("0", value: value, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.center)
                    .font(.system(size: 30, weight: .bold, design: .rounded).monospacedDigit())
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 84)
                    .focused($focused)
                    .selectAllOnEdit()

                Button {
                    value.wrappedValue = min(199, value.wrappedValue + 1)
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "plus.circle.fill").font(.system(size: 34))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)
                .accessibilityLabel("Plus one")
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Title

    var titleField: some View {
        HStack(spacing: 8) {
            TextField("Title", text: $project.title)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
            if project.hasCustomTitle {
                Button { project.resetTitle() } label: { Image(systemName: "arrow.counterclockwise") }
                    .accessibilityLabel("Reset title")
            }
        }
    }

    // MARK: Game Day

    var gameDayFields: some View {
        VStack(alignment: .leading, spacing: 12) {
            DatePicker("Date & time", selection: $project.date)
            TextField("Address", text: $project.address, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .autocorrectionDisabled()
                .focused($focused)
                .onChange(of: project.address) { _, _ in project.saveAddress() }

            VStack(alignment: .leading, spacing: 6) {
                Text("Text lines").font(.subheadline.weight(.semibold))
                ForEach(0..<5, id: \.self) { (index: Int) in
                    HStack(spacing: 8) {
                        Toggle("", isOn: lineOn(index)).labelsHidden()
                        TextField(linePlaceholder(index), text: lineText(index))
                            .textFieldStyle(.roundedBorder)
                            .autocorrectionDisabled()
                            .focused($focused)
                    }
                }
                caption("Layout, address and text lines are saved for the home team. Empty or switched-off lines are not shown.")
            }
        }
    }

    func linePlaceholder(_ index: Int) -> String {
        switch index {
            case 0  : return "Header (top)"
            case 1  : return "Subtitle (under the title)"
            case 2  : return "Extra line (under the address)"
            case 3  : return "Footer (bottom)"
            default : return "Extra line 2 (under the extra line)"
        }
    }

    func lineText(_ index: Int) -> Binding<String> {
        Binding(get: { project.extraTexts[index] },
                set: { (value: String) in
                    var list: [String] = project.extraTexts
                    list[index] = value
                    project.extraTexts = list
                })
    }

    func lineOn(_ index: Int) -> Binding<Bool> {
        Binding(get: { project.extraOn[index] },
                set: { (value: Bool) in
                    var list: [Bool] = project.extraOn
                    list[index] = value
                    project.extraOn = list
                })
    }

    // MARK: Show or hide the parts of the post

    var showSection: some View {
        KitSection("Show on the post", key: "match.show", open: false) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8, alignment: .leading)], alignment: .leading, spacing: 8) {
                if project.template.kind != .player { Toggle("Logos", isOn: $project.showLogos) }
                Toggle("Title", isOn: $project.showTitle)
                if project.template.kind == .player {
                    EmptyView()
                } else if project.template.kind == .gameDay {
                    Toggle("Date", isOn: $project.showDateTime)
                    Toggle("Time", isOn: $project.showTime)
                    Toggle("Address", isOn: $project.showAddress)
                    if project.logosFree { Toggle("vs", isOn: $project.freeVersus) }
                } else {
                    Toggle(project.logosAboveActive ? "vs" : "Line", isOn: $project.showSeparator)
                }
            }
            .toggleStyle(.button)
        }
    }
}
