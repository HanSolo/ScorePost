//
//  LogoColor.swift
//  ScorePost
//
//  The most striking color of a team logo (for plates and accents that match the team).
//

import UIKit


nonisolated enum LogoColor {
    /// "#RRGGBB" of the dominant saturated color, or nil if the logo has none (black, white, gray).
    static func dominantHex(of image: UIImage) -> String? {
        guard let cg = image.cgImage else { return nil }
        let side: Int = 32
        var pixels: [UInt8] = [UInt8](repeating: 0, count: side * side * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: &pixels, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4,
                                      space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.interpolationQuality = .medium
        context.draw(cg, in: CGRect(x: 0, y: 0, width: side, height: side))

        // 12 hue buckets, weighted by saturation * brightness
        var weight : [Double] = [Double](repeating: 0, count: 12)
        var sumR   : [Double] = [Double](repeating: 0, count: 12)
        var sumG   : [Double] = [Double](repeating: 0, count: 12)
        var sumB   : [Double] = [Double](repeating: 0, count: 12)
        for i in 0..<(side * side) {
            let alpha: Double = Double(pixels[i * 4 + 3]) / 255
            if alpha < 0.5 { continue }
            let r: Double = Double(pixels[i * 4])     / 255 / alpha
            let g: Double = Double(pixels[i * 4 + 1]) / 255 / alpha
            let b: Double = Double(pixels[i * 4 + 2]) / 255 / alpha
            let maxC: Double = max(r, max(g, b))
            let minC: Double = min(r, min(g, b))
            let delta: Double = maxC - minC
            if maxC < 0.18 || delta < 0.2 { continue }                      // too dark or too gray
            let saturation: Double = delta / maxC
            var hue: Double
            if maxC == r      { hue = (g - b) / delta }
            else if maxC == g { hue = 2 + (b - r) / delta }
            else              { hue = 4 + (r - g) / delta }
            hue = hue / 6
            if hue < 0 { hue += 1 }
            let bucket: Int = min(11, Int(hue * 12))
            let w: Double = saturation * maxC
            weight[bucket] += w
            sumR[bucket]   += r * w
            sumG[bucket]   += g * w
            sumB[bucket]   += b * w
        }
        var best: Int = 0
        for i in 1..<12 where weight[i] > weight[best] { best = i }
        guard weight[best] > 0 else { return nil }
        let r: Int = Int((sumR[best] / weight[best] * 255).rounded())
        let g: Int = Int((sumG[best] / weight[best] * 255).rounded())
        let b: Int = Int((sumB[best] / weight[best] * 255).rounded())
        return String(format: "#%02X%02X%02X", min(255, max(0, r)), min(255, max(0, g)), min(255, max(0, b)))
    }
}
