//
//  IconItem.swift
//  ScorePost
//
//  Own icons for the Game Day post (a symbol in front of the title, date, address and so on), for sports
//  that have no fitting SF Symbol. The library is shared by all leagues.
//
//  The image file is named after the id (see `fileName`), so a text style can refer to an icon by its
//  id alone ("icon:<id>") and export/import keeps working: ids travel with the package.
//
//  All properties have defaults and there are no unique constraints (CloudKit compatible).
//

import Foundation
import SwiftData


@Model
final class IconItem {
    var id        : UUID   = UUID()
    var name      : String = ""
    var createdAt : Date   = Date()

    init(name: String) {
        self.name = name
    }

    /// Trimmed PNG inside Application Support/Logos.
    var fileName: String { IconItem.fileName(for: id) }

    static func fileName(for id: UUID) -> String { id.uuidString + ".png" }

    /// The value stored in `ItemStyle.icon` for an own icon.
    static func reference(for id: UUID) -> String { "icon:" + id.uuidString }

    /// The id inside an `ItemStyle.icon` value, or nil if it is an SF Symbol name.
    static func id(fromReference value: String) -> UUID? {
        guard value.hasPrefix("icon:") else { return nil }
        return UUID(uuidString: String(value.dropFirst(5)))
    }
}
