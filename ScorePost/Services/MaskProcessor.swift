//
//  MaskProcessor.swift
//  ScorePost
//
//  Imports an overlay PNG and works out sensible defaults from its transparency:
//  - format       : from the aspect ratio (must match one of the supported formats)
//  - orientation  : a band across the canvas = horizontal, a tall band on one side = vertical left/right
//  - content box  : where logos and scores should go (the user can adjust it afterwards)
//  Pure functions, safe to run off the main thread.
//

import UIKit


nonisolated struct MaskAnalysis: Sendable {
    var format      : CanvasFormat
    var orientation : LayoutOrientation
    var box         : NormalizedRect
}


nonisolated enum MaskImportError: LocalizedError {
    case unreadable
    case unsupportedSize(Int, Int)
    case noTransparency

    var errorDescription: String? {
        switch self {
            case .unreadable:
                return "The file could not be read as an image."
            case .unsupportedSize(let w, let h):
                return "Size \(w)×\(h) does not match a supported format (4:5, 3:4, 1:1, 1.91:1, 16:9 or 9:16)."
            case .noTransparency:
                return "The image has no transparent area, so it would cover the whole photo. Export it as PNG with transparency."
        }
    }
}


nonisolated enum MaskProcessor {

    /// Decodes the PNG (alpha is kept), caps its size at 2400 px, and analyzes it.
    static func process(data: Data) throws -> (png: Data, analysis: MaskAnalysis) {
        guard let image = ImageLoader.downsampledCGImage(data: data, maxPixel: 2400) else { throw MaskImportError.unreadable }
        guard let format = detectFormat(width: image.width, height: image.height) else {
            throw MaskImportError.unsupportedSize(image.width, image.height)
        }
        guard let grid = AlphaGrid(image: image) else { throw MaskImportError.unreadable }
        guard grid.transparentFraction > 0.02 else { throw MaskImportError.noTransparency }
        guard let png = UIImage(cgImage: image).pngData() else { throw MaskImportError.unreadable }

        return (png, analyze(grid, format: format, forced: nil))
    }

    /// Detects the content box again for an already imported overlay and a chosen orientation.
    static func detectBox(fileName: String, format: CanvasFormat, orientation: LayoutOrientation) -> NormalizedRect? {
        guard let image = UIImage(contentsOfFile: MaskStore.shared.url(for: fileName).path)?.cgImage,
              let grid  = AlphaGrid(image: image) else { return nil }
        return analyze(grid, format: format, forced: orientation).box
    }

    static func detectFormat(width: Int, height: Int) -> CanvasFormat? {
        guard height > 0 else { return nil }
        let ratio = Double(width) / Double(height)
        return CanvasFormat.allCases.first { format in
            let target = Double(format.size.width / format.size.height)
            return abs(ratio / target - 1) < 0.02
        }
    }

    // MARK: - Analysis

    static func analyze(_ g: AlphaGrid, format: CanvasFormat, forced: LayoutOrientation?) -> MaskAnalysis {
        let gw = g.width
        let gh = g.height

        // Bounding box and centroid of the (mostly) opaque pixels
        var minX = gw, minY = gh, maxX = -1, maxY = -1
        var sumX = 0.0, sumY = 0.0, count = 0.0
        for y in 0..<gh {
            for x in 0..<gw where g.isOpaque(x, y) {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
                sumX += Double(x)
                sumY += Double(y)
                count += 1
            }
        }
        guard count > 0 else {
            let orientation = forced ?? .horizontal
            return MaskAnalysis(format: format, orientation: orientation,
                                box: SampleTemplates.defaultBox(format, orientation: orientation))
        }

        let bx0 = Double(minX) / Double(gw)
        let by0 = Double(minY) / Double(gh)
        let bx1 = Double(maxX + 1) / Double(gw)
        let by1 = Double(maxY + 1) / Double(gh)
        let bw  = bx1 - bx0
        let bh  = by1 - by0
        let cx  = sumX / count / Double(gw)
        let cy  = sumY / count / Double(gh)

        let orientation: LayoutOrientation
        if let forced {
            orientation = forced
        } else if bh >= 0.85 && bw <= 0.65 {
            orientation = cx < 0.5 ? .verticalLeft : .verticalRight
        } else {
            orientation = cy < 0.5 ? .horizontalTop : .horizontal
        }

        let box: NormalizedRect
        switch orientation {
            case .horizontal, .horizontalTop:
                if bh > 0.6 {
                    // The overlay is not a band, so there is nothing to detect: use the built-in default.
                    box = SampleTemplates.defaultBox(format, orientation: orientation)
                } else {
                    let y0 = by0 + 0.12 * bh
                    let y1 = by1 - 0.12 * bh
                    box = NormalizedRect(x: 0.05, y: y0, width: 0.90, height: y1 - y0)
                }

            case .verticalLeft, .verticalRight:
                if bw > 0.7 {
                    box = SampleTemplates.defaultBox(format, orientation: orientation)
                } else {
                    // Width: how far the opaque column reaches from its edge; use a low percentile so
                    // the box also fits where the artwork is narrow.
                    let y0 = 0.14
                    let y1 = 0.87
                    let fromLeft = orientation == .verticalLeft
                    var extents: [Double] = []
                    for row in Int(y0 * Double(gh))..<Int(y1 * Double(gh)) {
                        var n = 0
                        if fromLeft {
                            while n < gw && g.isOpaque(n, row) { n += 1 }
                        } else {
                            while n < gw && g.isOpaque(gw - 1 - n, row) { n += 1 }
                        }
                        extents.append(Double(n) / Double(gw))
                    }
                    extents.sort()
                    let p20    = extents.isEmpty ? 0.3 : extents[Int(Double(extents.count - 1) * 0.2)]
                    let margin = 0.03
                    let w      = max(0.12, p20 - 2 * margin)
                    let x0     = fromLeft ? margin : 1 - margin - w
                    box = NormalizedRect(x: x0, y: y0, width: w, height: y1 - y0)
                }
        }
        return MaskAnalysis(format: format, orientation: orientation, box: box)
    }
}


/// Alpha channel of an image on a coarse grid (270 px wide).
nonisolated struct AlphaGrid {
    let width  : Int
    let height : Int
    private let alpha: [UInt8]

    init?(image: CGImage, gridWidth: Int = 270) {
        let gw = gridWidth
        let gh = max(1, Int((Double(gw) * Double(image.height) / Double(image.width)).rounded()))
        var pixels = [UInt8](repeating: 0, count: gw * gh * 4)

        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(data: buffer.baseAddress, width: gw, height: gh,
                                          bitsPerComponent: 8, bytesPerRow: gw * 4,
                                          space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .medium
            context.draw(image, in: CGRect(x: 0, y: 0, width: gw, height: gh))
            return true
        }
        guard drawn else { return nil }

        self.width  = gw
        self.height = gh
        self.alpha  = stride(from: 3, to: pixels.count, by: 4).map { pixels[$0] }
    }

    /// Row 0 is the top row of the image.
    func isOpaque(_ x: Int, _ y: Int) -> Bool {
        alpha[y * width + x] >= 128
    }

    var transparentFraction: Double {
        Double(alpha.filter { $0 < 128 }.count) / Double(alpha.count)
    }
}
