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

    // MARK: - ISO

    /// ISO value of a photo file (JPEG, HEIC or RAW), nil if the file does not say.
    static func iso(url: URL) -> Int? {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let options: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source: CGImageSource = CGImageSourceCreateWithURL(url as CFURL, options) else { return nil }
        return iso(source: source)
    }

    /// ISO value of photo data, nil if the data does not say.
    static func iso(data: Data) -> Int? {
        let options: CFDictionary = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source: CGImageSource = CGImageSourceCreateWithData(data as CFData, options) else { return nil }
        return iso(source: source)
    }

    private static func iso(source: CGImageSource) -> Int? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let exif = properties[kCGImagePropertyExifDictionary] as? [CFString: Any] else { return nil }
        if let list = exif[kCGImagePropertyExifISOSpeedRatings] as? [NSNumber], let first: NSNumber = list.first {
            return first.intValue
        }
        if let single = exif[kCGImagePropertyExifISOSpeed] as? NSNumber { return single.intValue }
        return nil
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
                let xmp  : Int? = rating(inHead: head)
                let sony : Int? = sonyRating(inHead: head)
                // XMP first; Sony cameras keep the rating in their MakerNote instead
                result.rating = (xmp ?? 0) > 0 ? xmp : (sony ?? xmp)
            }
        }
        return result
    }

    // MARK: - Sony

    /// Sony writes no XMP: the rating is tag 0x2002 of the Sony MakerNote (0...5). Found by walking the TIFF
    /// structure (IFD0 -> Exif IFD -> MakerNote), which works for ARW and for JPEG from the same camera.
    /// (Checked with an ILCE-7 ARW whose rating was set to 5 by a tool; not yet with an in-camera rating.)
    static func sonyRating(inHead data: Data) -> Int? {
        guard let base: Int = tiffStart(in: data), base + 8 <= data.count else { return nil }
        let little: Bool = data[base] == 0x49

        func u16(_ at: Int) -> Int? {
            guard at >= 0, at + 2 <= data.count else { return nil }
            let a: Int = Int(data[at])
            let b: Int = Int(data[at + 1])
            return little ? (a | (b << 8)) : ((a << 8) | b)
        }
        func u32(_ at: Int) -> Int? {
            guard let first: Int = u16(at), let second: Int = u16(at + 2) else { return nil }
            return little ? (first | (second << 16)) : ((first << 16) | second)
        }
        /// Position of the value of tag `wanted` in the IFD at `ifd` (the 4 bytes after tag, type and count), and its type.
        func find(_ wanted: Int, ifd: Int) -> (valueAt: Int, type: Int, count: Int)? {
            guard let n: Int = u16(ifd), n < 500 else { return nil }
            for i in 0..<n {
                let entry: Int = ifd + 2 + i * 12
                guard let tag: Int = u16(entry), let type: Int = u16(entry + 2), let count: Int = u32(entry + 4) else { return nil }
                if tag == wanted { return (entry + 8, type, count) }
            }
            return nil
        }

        guard let ifd0Offset: Int = u32(base + 4) else { return nil }
        let ifd0: Int = base + ifd0Offset
        // Only Sony: tag 0x2002 means something else for other makes
        guard let make = find(0x010F, ifd: ifd0), make.count >= 4, make.count > 4,
              let makeOffset: Int = u32(make.valueAt), base + makeOffset + 4 <= data.count else { return nil }
        let text: [UInt8] = Array(data[(base + makeOffset)..<(base + makeOffset + 4)])
        guard text == [0x53, 0x4F, 0x4E, 0x59] else { return nil }                      // "SONY"

        guard let exif = find(0x8769, ifd: ifd0), let exifOffset: Int = u32(exif.valueAt) else { return nil }
        guard let note = find(0x927C, ifd: base + exifOffset), let noteOffset: Int = u32(note.valueAt) else { return nil }
        var noteIFD: Int = base + noteOffset
        if noteIFD + 9 <= data.count, Array(data[noteIFD..<(noteIFD + 8)]) == Array("SONY DSC".utf8) { noteIFD += 12 }

        guard let entry = find(0x2002, ifd: noteIFD) else { return nil }
        let value: Int?
        switch entry.type {
            case 3  : value = u16(entry.valueAt)
            case 4  : value = u32(entry.valueAt)
            default : value = nil
        }
        guard let rating: Int = value, rating >= 0, rating <= 5 else { return nil }
        return rating
    }

    /// Start of the TIFF structure: the file itself for TIFF-based RAW formats, behind "Exif" for a JPEG.
    private static func tiffStart(in data: Data) -> Int? {
        if data.count > 8 {
            let little: Bool = data[0] == 0x49 && data[1] == 0x49 && data[2] == 0x2A && data[3] == 0x00
            let big   : Bool = data[0] == 0x4D && data[1] == 0x4D && data[2] == 0x00 && data[3] == 0x2A
            if little || big { return 0 }
        }
        let marker: Data = Data([0x45, 0x78, 0x69, 0x66, 0x00, 0x00])                    // "Exif\0\0"
        if let found = data.range(of: marker, options: [], in: 0..<min(data.count, 65_536)) { return found.upperBound }
        return nil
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
        cache.countLimit = 250
    }

    func image(for url: URL, maxPixel: CGFloat) async -> UIImage? {
        let path: String = url.path + "|" + String(Int(maxPixel))
        if let hit = cache.object(forKey: path as NSString) { return hit }
        let flag = CancelFlag()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { (continuation: CheckedContinuation<UIImage?, Never>) in
                queue.addOperation {
                    if flag.isCancelled { continuation.resume(returning: nil); return }
                    var result: UIImage?
                    if let cg = PhotoFiles.thumbnail(url: url, maxPixel: maxPixel) {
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
