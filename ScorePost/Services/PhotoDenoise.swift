//
//  PhotoDenoise.swift
//  ScorePost
//
//  Noise reduction for high-ISO photos (sports halls). Two steps with Core Image:
//  1. Color noise: the colors are blurred, the brightness of the original is kept.
//  2. Brightness noise: Core Image's noise reduction.
//

import UIKit
import CoreImage
import CoreImage.CIFilterBuiltins


nonisolated enum PhotoDenoise {
    /// CIContext is thread-safe; `nonisolated(unsafe)` lets the background task use it.
    private static let context: CIContext = CIContext(options: [.cacheIntermediates: false])

    /// The photo with noise reduced. `strength` 0...1. nil if nothing is to be done or Core Image failed.
    nonisolated static func apply(_ image: UIImage, strength: Double) -> UIImage? {
        let amount: Double = min(max(strength, 0), 1)
        guard amount > 0.004, let cg: CGImage = image.cgImage else { return nil }
        guard let space: CGColorSpace = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }

        let input  : CIImage = CIImage(cgImage: cg)
        let extent : CGRect  = input.extent
        let longest: Double  = Double(max(extent.width, extent.height))

        // 1. Color noise: blurred copy gives hue and saturation, the original gives the brightness
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = input.clampedToExtent()
        blur.radius     = Float(longest * 0.0025 * amount)
        let blurred: CIImage = (blur.outputImage ?? input).cropped(to: extent)

        let mix = CIFilter.luminosityBlendMode()
        mix.inputImage      = blurred
        mix.backgroundImage = input
        let colorClean: CIImage = (mix.outputImage ?? input).cropped(to: extent)

        // 2. Brightness noise
        let reduce = CIFilter.noiseReduction()
        reduce.inputImage = colorClean
        reduce.noiseLevel = Float(0.004 + 0.04 * amount)
        reduce.sharpness  = 0.5
        let output: CIImage = (reduce.outputImage ?? colorClean).cropped(to: extent)

        guard let result: CGImage = context.createCGImage(output, from: extent, format: .RGBA8, colorSpace: space) else { return nil }
        return UIImage(cgImage: result, scale: image.scale, orientation: image.imageOrientation)
    }
}
