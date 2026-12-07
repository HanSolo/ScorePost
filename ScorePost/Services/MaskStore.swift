//
//  MaskStore.swift
//  ScorePost
//
//  Files of the imported overlays (Application Support/Masks) plus small cached thumbnails.
//

import UIKit
import ImageIO


nonisolated final class MaskStore: @unchecked Sendable {
    static let shared = MaskStore()

    private let directory  = AppDirectories.subdirectory("Masks")
    private let thumbCache = NSCache<NSString, UIImage>()

    func url(for fileName: String) -> URL {
        directory.appendingPathComponent(fileName)
    }

    func exists(_ fileName: String) -> Bool {
        FileManager.default.fileExists(atPath: url(for: fileName).path)
    }

    /// Stores PNG data and returns the new file name.
    func save(pngData: Data) throws -> String {
        let name = UUID().uuidString + ".png"
        try pngData.write(to: url(for: name), options: .atomic)
        return name
    }

    func delete(_ fileName: String) {
        guard !fileName.isEmpty else { return }
        thumbCache.removeAllObjects()
        try? FileManager.default.removeItem(at: url(for: fileName))
    }

    /// Small version of an overlay for lists and the box editor (decoded with ImageIO, cached).
    func thumbnail(for fileName: String, maxPixel: CGFloat = 200) -> UIImage? {
        let key = "\(fileName)|\(Int(maxPixel))" as NSString
        if let hit = thumbCache.object(forKey: key) { return hit }

        guard let source = CGImageSourceCreateWithURL(url(for: fileName) as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways : true,
            kCGImageSourceCreateThumbnailWithTransform   : true,
            kCGImageSourceShouldCacheImmediately         : true,
            kCGImageSourceThumbnailMaxPixelSize          : maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let image = UIImage(cgImage: cg, scale: 1, orientation: .up)
        thumbCache.setObject(image, forKey: key)
        return image
    }
}
