//
//  DateFormatEditor.swift
//  ScorePost
//
//  How the date or the time of the Game Day post is written: a ready-made style, a pattern of your own
//  ("dd MMMM yyyy"), the language of the month names, or an own text ("TONIGHT") that replaces it completely.
//

import SwiftUI


struct DateFormatEditor: View {
    @Bindable var project : EditorProject
    /// true: the date, false: the time.
    let isDate : Bool
    @FocusState.Binding var focused : Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if isDate {
                KitRow("Date format") {
                    Picker("Date format", selection: dateStyleBinding) {
                        ForEach(PostDateStyle.allCases) { (style: PostDateStyle) in Text(style.title).tag(style) }
                    }
                    .labelsHidden()
                }
                KitRow("Language") {
                    Picker("Language", selection: languageBinding) {
                        ForEach(PostDateLanguage.allCases) { (language: PostDateLanguage) in Text(language.title).tag(language) }
                    }
                    .labelsHidden()
                }
                TextField("Own pattern (e.g. dd MMMM yyyy)", text: patternBinding(\.datePattern))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($focused)
                TextField("Own text (e.g. TONIGHT)", text: Binding(get: { project.dateText }, set: { (value: String) in project.dateText = value }))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
            } else {
                KitRow("Time format") {
                    Picker("Time format", selection: timeStyleBinding) {
                        ForEach(PostTimeStyle.allCases) { (style: PostTimeStyle) in Text(style.title).tag(style) }
                    }
                    .labelsHidden()
                }
                TextField("Own pattern (e.g. HH:mm 'Uhr')", text: patternBinding(\.timePattern))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($focused)
                TextField("Own text (e.g. TIP-OFF 7 PM)", text: Binding(get: { project.timeText }, set: { (value: String) in project.timeText = value }))
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .focused($focused)
            }
            InfoNote(text: "Pattern letters: dd day, MMMM month name, MMM short month, yyyy year, EEEE weekday, HH hour, mm minute. Fixed text goes in 'single quotes'. Month and weekday names follow the language. A pattern replaces the format above, an own text replaces everything. Capitals are switched on under the effects of this text.")
        }
    }

    private var languageBinding: Binding<PostDateLanguage> {
        Binding(get: { PostDateLanguage(rawValue: project.textSettings.dateLanguage ?? "") ?? .en },
                set: { (value: PostDateLanguage) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.dateLanguage = value == .en ? nil : value.rawValue
                    project.textSettings = settings
                })
    }

    private func patternBinding(_ keyPath: WritableKeyPath<TextStyleSettings, String?>) -> Binding<String> {
        Binding(get: { project.textSettings[keyPath: keyPath] ?? "" },
                set: { (value: String) in
                    var settings: TextStyleSettings = project.textSettings
                    settings[keyPath: keyPath] = value.isEmpty ? nil : value
                    project.textSettings = settings
                })
    }

    private var dateStyleBinding: Binding<PostDateStyle> {
        Binding(get: { PostDateStyle(rawValue: project.textSettings.dateStyle ?? "") ?? .numeric },
                set: { (value: PostDateStyle) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.dateStyle = value.rawValue
                    project.textSettings = settings
                })
    }

    private var timeStyleBinding: Binding<PostTimeStyle> {
        Binding(get: { PostTimeStyle(rawValue: project.textSettings.timeStyle ?? "") ?? .h24 },
                set: { (value: PostTimeStyle) in
                    var settings: TextStyleSettings = project.textSettings
                    settings.timeStyle = value.rawValue
                    project.textSettings = settings
                })
    }
}
