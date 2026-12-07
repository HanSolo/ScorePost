//
//  AppDirectories.swift
//  ScorePost
//

import Foundation


nonisolated enum AppDirectories {
    /// Application Support/<name>, created on demand.
    static func subdirectory(_ name: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir  = base.appendingPathComponent(name, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}
