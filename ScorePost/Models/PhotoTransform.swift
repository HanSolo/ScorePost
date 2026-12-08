//
//  PhotoTransform.swift
//  ScorePost
//
//  Zoom/pan state of the background photo. It is stored relative to the PHOTO
//  (not in screen points), so it survives format changes and preview scaling.
//

import Foundation
import CoreGraphics


nonisolated struct PhotoTransform: Codable, Equatable {
    static let maxScale: CGFloat = 8

    /// 1 = photo exactly fills the canvas (aspect fill), larger = zoomed in.
    var scale  : CGFloat = 1
    /// Point of the photo (0...1 in both axes) that sits in the center of the canvas.
    var center : CGPoint = CGPoint(x: 0.5, y: 0.5)

    /// Size of the photo as drawn on the canvas, in canvas pixels.
    func displaySize(photoSize: CGSize, canvas: CGSize) -> CGSize {
        let fill = max(canvas.width / photoSize.width, canvas.height / photoSize.height)
        let s    = fill * min(max(scale, 1), Self.maxScale)
        return CGSize(width: photoSize.width * s, height: photoSize.height * s)
    }

    /// Limits scale and center so the photo always covers the whole canvas.
    func clamped(photoSize: CGSize, canvas: CGSize) -> PhotoTransform {
        var t   = self
        t.scale = min(max(scale, 1), Self.maxScale)
        let size = t.displaySize(photoSize: photoSize, canvas: canvas)
        let hx   = canvas.width  / 2 / size.width     // <= 0.5 because size >= canvas
        let hy   = canvas.height / 2 / size.height
        t.center = CGPoint(x: min(max(center.x, hx), 1 - hx),
                           y: min(max(center.y, hy), 1 - hy))
        return t
    }

    /// Where the photo is drawn on the canvas (canvas pixels, origin top-left).
    func frame(photoSize: CGSize, canvas: CGSize) -> CGRect {
        let t    = clamped(photoSize: photoSize, canvas: canvas)
        let size = t.displaySize(photoSize: photoSize, canvas: canvas)
        return CGRect(x: canvas.width  / 2 - t.center.x * size.width,
                      y: canvas.height / 2 - t.center.y * size.height,
                      width: size.width, height: size.height)
    }
}
