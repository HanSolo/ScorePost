//
//  Sponsor.swift
//  ScorePost
//
//  Logos of sponsors. A game can be sponsored by a company: its logo is placed on top of the post
//  as an optional extra layer. The library is shared by all leagues; which sponsor a post uses
//  (and how large it is) is saved per kind of post and league.
//
//  All properties have defaults and there are no unique constraints (CloudKit compatible).
//

import Foundation
import SwiftData
import UIKit


@Model
final class Sponsor {
    var id        : UUID   = UUID()
    var name      : String = ""
    /// Trimmed PNG inside Application Support/Logos (aspect ratio kept, not squared).
    var fileName  : String = ""
    var createdAt : Date   = Date()

    init(name: String, fileName: String) {
        self.name     = name
        self.fileName = fileName
    }
}


/// Plain value copy of a sponsor that the editor works with (see TeamRef).
struct SponsorRef: Hashable, Identifiable {
    let id       : UUID
    let name     : String
    let fileName : String
    /// Width divided by height of the image.
    let aspect   : Double

    init(_ sponsor: Sponsor) {
        self.id       = sponsor.id
        self.name     = sponsor.name
        self.fileName = sponsor.fileName
        if let size = LogoStore.shared.image(named: sponsor.fileName)?.size, size.width > 0, size.height > 0 {
            self.aspect = Double(size.width / size.height)
        } else {
            self.aspect = 1
        }
    }
}
