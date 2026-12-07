//
//  TemplateStore.swift
//  ScorePost
//
//  Holds the templates the editor can choose from. For now only the built-in ones.
//  User templates (custom masks + slot layout) will be added as JSON files in
//  Application Support/Templates and appended here.
//

import Foundation
import Observation


@Observable
final class TemplateStore {
    static let shared = TemplateStore()

    var templates: [Template] = SampleTemplates.all
}
