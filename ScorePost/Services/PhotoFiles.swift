//
//  PhotoFiles.swift
//  ScorePost
//
//  Photos from the Files app and from camera folders: JPEG, HEIC, PNG and RAW (decoded by iOS itself:
//  Sony ARW, Canon CR2/CR3, Nikon NEF, Fujifilm RAF, Panasonic RW2, Leica DNG ...). Which camera models work
//  depends on the iOS version. Also reads the capture time and the in-camera star rating of a file.
//

import UIKit
import CoreImage
import ImageIO
import UniformTypeIdentifiers


/// What the browser needs to know about a file besides its name.
nonisolated struct PhotoInfo: Sendable {
    var url         : URL
    var captureDate : Date?
    /// 0...5, nil if the file has no rating. Rejected (-1) counts as no rating.
    var rating      : Int?
}


nonisolated enum PhotoFiles {
    static let rawExtensions: Set<String> = [
        "arw", "sr2", "srf", "cr2", "cr3", "crw", "nef", "nrw", "raf", "rw2", "rwl", "dng",
        "orf", "pef", "srw", "3fr", "erf", "iiq", "kdc", "mrw", "raw"
    ]
    static let imageExtensions: Set<String> = ["jpg", "jpeg", "jpe", "heic", "heif", "png", "tif", "tiff"]

    static func isRaw(_ url: URL) -> Bool {
        let ext: String = url.pathExtension.lowercased()
        if rawExtensions.contains(ext) { return true }
        if let type = UTType(filenameExtension: ext), type.conforms(to: .rawImage) { return true }
        return false
    }

    static func isSupported(_ url: URL) -> Bool {
        let ext: String = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) || rawExtensions.contains(ext) { return true }
        if let type = UTType(filenameExtension: ext), type.conforms(to: .image) { return true }
        return false
    }

    // MARK: - Loading

    private static let ciContext: CIContext = CIContext(options: [.cacheIntermediates: false])

    /// The photo for the editor, at most `maxPixel` on the longest side and with the orientation applied.
    static func load(url: URL, maxPixel: CGFloat) -> UIImage? {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        if isRaw(url), let image = decodeRaw(url: url, maxPixel: maxPixel) { return image }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        return ImageLoader.downsampled(data: data, maxPixel: maxPixel)
    }

    /// Core Image's RAW decoder, scaled while decoding: a 45 MP RAW is never held at full size.
    private static func decodeRaw(url: URL, maxPixel: CGFloat) -> UIImage? {
        guard let filter = CIRAWFilter(imageURL: url) else { return nil }
        let native: CGSize = filter.nativeSize
        let longest: CGFloat = max(native.width, native.height)
        if longest > maxPixel, longest > 0 { filter.scaleFactor = Float(maxPixel / longest) }
        guard let output: CIImage = filter.outputImage else { return nil }
        guard let space: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        guard let cg: CGImage = ciContext.createCGImage(output, from: output.extent, format: .RGBA8, colorSpace: space) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }

    // MARK: - Thumbnails

    /// A thumbnail for the browser. Uses the preview inside the file when it is big enough (fast), otherwise
    /// creates one from the image.
    static func thumbnail(url: URL, maxPixel: CGFloat) -> CGImage? {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let sourceOptions: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source: CGImageSource = CGImageSourceCreateWithURL(url as CFURL, sourceOptions) else { return nil }
        var options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageIfAbsent : true,
            kCGImageSourceCreateThumbnailWithTransform     : true,
            kCGImageSourceShouldCacheImmediately           : true,
            kCGImageSourceThumbnailMaxPixelSize            : maxPixel
        ]
        if let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
           CGFloat(max(cg.width, cg.height)) >= maxPixel * 0.7 {
            return cg
        }
        // The embedded preview is too small: decode from the image itself
        options[kCGImageSourceCreateThumbnailFromImageIfAbsent] = nil
        options[kCGImageSourceCreateThumbnailFromImageAlways]   = true
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    // MARK: - Metadata

    private static let exifDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale     = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return formatter
    }()

    static func info(url: URL) -> PhotoInfo {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        var result = PhotoInfo(url: url, captureDate: nil, rating: nil)
        let sourceOptions: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        if let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions),
           let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let text = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            result.captureDate = exifDateFormatter.date(from: text)
        }
        if let handle = try? FileHandle(forReadingFrom: url) {
            defer { try? handle.close() }
            if let head = try? handle.read(upToCount: 196_608) {
                result.rating = rating(inHead: head)
            }
        }
        return result
    }

    /// The in-camera star rating: cameras write it as the XMP property xmp:Rating near the start of the file
    /// (checked with a Nikon Z9 NEF; other brands may store it elsewhere).
    static func rating(inHead data: Data) -> Int? {
        let key: Data = Data("xmp:Rating".utf8)
        var from: Int = data.startIndex
        while from < data.endIndex, let found = data.range(of: key, options: [], in: from..<data.endIndex) {
            var i: Int = found.upperBound
            while i < data.endIndex, data[i] == 0x20 { i += 1 }
            if i < data.endIndex, data[i] == 0x3E || data[i] == 0x3D {      // ">" or "="
                i += 1
                if i < data.endIndex, data[i] == 0x22 || data[i] == 0x27 { i += 1 }
                if i < data.endIndex, data[i] == 0x2D { return nil }          // "-1": rejected
                var value: Int = 0
                var digits: Int = 0
                while i < data.endIndex, data[i] >= 0x30, data[i] <= 0x39, digits < 2 {
                    value = value * 10 + Int(data[i] - 0x30)
                    digits += 1
                    i += 1
                }
                return digits == 0 ? nil : min(value, 5)
            }
            from = found.upperBound
        }
        return nil
    }
}


/// Thumbnails for the browser: two at a time (decoding RAW files takes memory), cancelled when a cell scrolls away.
nonisolated final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSString, UIImage>()
    private let queue = OperationQueue()

    private final class CancelFlag: @unchecked Sendable {
        private let lock = NSLock()
        private var value = false
        var isCancelled: Bool { lock.lock(); defer { lock.unlock() }; return value }
        func cancel() { lock.lock(); value = true; lock.unlock() }
    }

    init() {
        queue.maxConcurrentOperationCount = 2
        queue.qualityOfService = .userInitiated
        cache.countLimit = 400
    }

    func image(for url: URL) async -> UIImage? {
        let path: String = url.path
        if let hit = cache.object(forKey: path as NSString) { return hit }
        let flag = CancelFlag()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
                queue.addOperation {
                    if flag.isCancelled { continuation.resume(returning: nil); return }
                    var result: UIImage?
                    if let cg = PhotoFiles.thumbnail(url: url, maxPixel: 480) {
                        let image = UIImage(cgImage: cg)
                        self.cache.setObject(image, forKey: path as NSString)
                        result = image
                    }
                    continuation.resume(returning: result)
                }
            }
        } onCancel: {
            flag.cancel()
        }
    }
}


/// The camera folder the person chose: remembered across launches with a bookmark and kept open while the app runs.
final class FolderAccess {
    static let shared = FolderAccess()
    private let key = "photoFolderBookmark"
    private var current: URL?

    /// The remembered folder, opened for reading, or nil if there is none (or it is gone).
    func restore() -> URL? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        var stale: Bool = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &stale) else {
            UserDefaults.standard.removeObject(forKey: key)
            return nil
        }
        activate(url)
        if stale { save(url) }
        return url
    }

    func choose(_ url: URL) {
        activate(url)
        save(url)
    }

    func forget() {
        current?.stopAccessingSecurityScopedResource()
        current = nil
        UserDefaults.standard.removeObject(forKey: key)
    }

    private func activate(_ url: URL) {
        if current != url { current?.stopAccessingSecurityScopedResource() }
        _ = url.startAccessingSecurityScopedResource()
        current = url
    }

    private func save(_ url: URL) {
        if let data = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
