//
//  Item.swift
//  ScorePost
//
//  Created by Gerrit Grunwald on 07.12.26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
