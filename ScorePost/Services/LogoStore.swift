//
//  LogoStore.swift
//  ScorePost
//

import UIKit


final class LogoStore: @unchecked Sendable {
    static let shared = LogoStore()

    private let cache     = NSCache<NSString, UIImage>()
    private let directory = AppDirectories.subdirectory("Logos")

    func image(named fileName: String) -> UIImage? {
        guard !fileName.isEmpty else { return nil }
        if let hit = cache.object(forKey: fileName as NSString) { return hit }
        let path = directory.appendingPathComponent(fileName).path
        guard let image = UIImage(contentsOfFile: path) else { return nil }
        cache.setObject(image, forKey: fileName as NSString)
        return image
    }

    /// The raw file (for the export of a package).
    func data(named fileName: String) -> Data? {
        guard !fileName.isEmpty else { return nil }
        return try? Data(contentsOf: directory.appendingPathComponent(fileName))
    }

    /// Stores normalized PNG data and returns the new file name.
    func save(pngData: Data) throws -> String {
        let name = UUID().uuidString + ".png"
        try pngData.write(to: directory.appendingPathComponent(name), options: .atomic)
        return name
    }

    /// Stores PNG data under a given file name (own icons: the name comes from the icon's id).
    func save(pngData: Data, as fileName: String) throws -> String {
        try pngData.write(to: directory.appendingPathComponent(fileName), options: .atomic)
        cache.removeObject(forKey: fileName as NSString)
        return fileName
    }

    func delete(_ fileName: String) {
        guard !fileName.isEmpty else { return }
        cache.removeObject(forKey: fileName as NSString)
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(fileName))
    }
}
