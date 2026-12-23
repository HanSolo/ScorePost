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
    /// Below 1 the photo is smaller than the canvas (zoomed out); a blurred copy fills the rest.
    static let minScale: CGFloat = 0.25

    /// 1 = photo exactly fills the canvas (aspect fill), larger = zoomed in, smaller = zoomed out.
    var scale  : CGFloat = 1
    /// Point of the photo (0...1 in both axes) that sits in the center of the canvas.
    var center : CGPoint = CGPoint(x: 0.5, y: 0.5)

    /// Size of the photo as drawn on the canvas, in canvas pixels.
    func displaySize(photoSize: CGSize, canvas: CGSize) -> CGSize {
        let fill = max(canvas.width / photoSize.width, canvas.height / photoSize.height)
        let s    = fill * min(max(scale, Self.minScale), Self.maxScale)
        return CGSize(width: photoSize.width * s, height: photoSize.height * s)
    }

    /// Limits scale and center: a bigger photo can be moved in every direction, a smaller one
    /// stays completely inside the canvas.
    func clamped(photoSize: CGSize, canvas: CGSize) -> PhotoTransform {
        var t   = self
        t.scale = min(max(scale, Self.minScale), Self.maxScale)
        let size = t.displaySize(photoSize: photoSize, canvas: canvas)
        let hx   = canvas.width  / 2 / size.width     // <= 0.5 if the photo is wider than the canvas
        let hy   = canvas.height / 2 / size.height
        t.center = CGPoint(x: Self.limit(center.x, hx), y: Self.limit(center.y, hy))
        return t
    }

    /// `half` is half the canvas as a fraction of the photo. A photo bigger than the canvas can be moved freely, up to
    /// the point where an edge of the photo reaches the middle of the canvas (the user decides whether borders show;
    /// a blurred copy fills them). A smaller photo stays completely inside.
    private static func limit(_ value: CGFloat, _ half: CGFloat) -> CGFloat {
        if half <= 0.5 { return min(max(value, 0), 1) }
        return min(max(value, 1 - half), half)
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
