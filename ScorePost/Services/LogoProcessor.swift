//
//  LogoProcessor.swift
//  ScorePost
//
//  Normalizes imported logos: trims transparent padding, fits the result into a
//  transparent square (aspect ratio kept) with at most `maxSide` pixels.
//  Pure functions, safe to run off the main thread.
//

import UIKit


nonisolated enum LogoProcessor {

    static func normalizedPNG(from data: Data, maxSide: CGFloat = 512) -> Data? {
        guard let decoded = ImageLoader.downsampledCGImage(data: data, maxPixel: 2048) else { return nil }

        let crop    = contentRect(of: decoded) ?? CGRect(x: 0, y: 0, width: decoded.width, height: decoded.height)
        guard let cropped = decoded.cropping(to: crop) else { return nil }

        let w       = CGFloat(cropped.width)
        let h       = CGFloat(cropped.height)
        let longest = max(w, h)
        let scale   = min(1, maxSide / longest)          // never upscale
        let side    = max(1, (longest * scale).rounded())
        let drawW   = w * scale
        let drawH   = h * scale

        let format  = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = false

        let image = UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
            UIImage(cgImage: cropped).draw(in: CGRect(x: (side - drawW) / 2, y: (side - drawH) / 2,
                                                      width: drawW, height: drawH))
        }
        return image.pngData()
    }

    /// For sponsor logos: trims transparent padding like `normalizedPNG`, but keeps the aspect ratio
    /// (sponsor logos are often wide), at most `maxSide` pixels on the longer side.
    static func trimmedPNG(from data: Data, maxSide: CGFloat = 1024) -> Data? {
        guard let decoded = ImageLoader.downsampledCGImage(data: data, maxPixel: 2048) else { return nil }

        let crop    = contentRect(of: decoded) ?? CGRect(x: 0, y: 0, width: decoded.width, height: decoded.height)
        guard let cropped = decoded.cropping(to: crop) else { return nil }

        let w       = CGFloat(cropped.width)
        let h       = CGFloat(cropped.height)
        let scale   = min(1, maxSide / max(w, h))          // never upscale
        let size    = CGSize(width: max(1, (w * scale).rounded()), height: max(1, (h * scale).rounded()))

        let format  = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = false

        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            UIImage(cgImage: cropped).draw(in: CGRect(origin: .zero, size: size))
        }
        return image.pngData()
    }

    /// Bounding box (pixels, origin top-left) of all pixels that are not (nearly) transparent.
    private static func contentRect(of image: CGImage) -> CGRect? {
        let w = image.width
        let h = image.height
        var pixels = [UInt8](repeating: 0, count: w * h * 4)

        return pixels.withUnsafeMutableBytes { buffer -> CGRect? in
            guard let context = CGContext(data: buffer.baseAddress, width: w, height: h,
                                          bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))

            let bytes = buffer.bindMemory(to: UInt8.self)
            var minX = w, minY = h, maxX = -1, maxY = -1
            for y in 0..<h {
                for x in 0..<w where bytes[(y * w + x) * 4 + 3] > 8 {
                    if x < minX { minX = x }
                    if x > maxX { maxX = x }
                    if y < minY { minY = y }
                    if y > maxY { maxY = y }
                }
            }
            guard maxX >= minX, maxY >= minY else { return nil }
            return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        }
    }
}
