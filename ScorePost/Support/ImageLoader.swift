//
//  ImageLoader.swift
//  ScorePost
//

import UIKit
import ImageIO


nonisolated enum ImageLoader {
    /// Decodes image data downsampled to at most `maxPixel` on the longest side and
    /// with the EXIF orientation applied (the result is always "up").
    static func downsampledCGImage(data: Data, maxPixel: CGFloat) -> CGImage? {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions) else { return nil }

        // Never scale up: cap the target at the real size of the image.
        var target = maxPixel
        if let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
           let w = (properties[kCGImagePropertyPixelWidth]  as? NSNumber)?.doubleValue,
           let h = (properties[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue {
            target = min(maxPixel, CGFloat(max(w, h)))
        }

        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways : true,
            kCGImageSourceCreateThumbnailWithTransform   : true,
            kCGImageSourceShouldCacheImmediately         : true,
            kCGImageSourceThumbnailMaxPixelSize          : target
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    static func downsampled(data: Data, maxPixel: CGFloat) -> UIImage? {
        guard let cg = downsampledCGImage(data: data, maxPixel: maxPixel) else { return nil }
        return UIImage(cgImage: cg, scale: 1, orientation: .up)
    }
}
