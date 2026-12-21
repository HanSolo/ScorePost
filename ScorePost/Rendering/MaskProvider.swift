//
//  MaskProvider.swift
//  ScorePost
//
//  Returns the overlay image for a template variant. Built-in overlays are drawn from the
//  slot layout; imported overlays (PNG files) are loaded from Application Support/Masks.
//  Both are cached: the canvas is redrawn on every pinch/drag frame.
//

import UIKit
import SwiftUI


@MainActor
enum MaskProvider {
    private static var cache: [String: UIImage] = [:]

    static func image(for template: Template, variant: TemplateVariant) -> UIImage? {
        switch variant.mask {
            case .none:
                return nil

            case .file(let name):
                let key = "file|\(name)"
                if let hit = cache[key] { return hit }
                guard let image = UIImage(contentsOfFile: MaskStore.shared.url(for: name).path) else { return nil }
                cache[key] = image
                return image

            case .generated:
                let key = "gen|\(template.id)|\(variant.format.rawValue)|\(variant.orientation.rawValue)|\(Int((variant.dim * 100).rounded()))|\(variant.overlayHex ?? "")|\(variant.layoutKey)"
                if let hit = cache[key] { return hit }
                let image = BuiltInMasks.draw(kind: template.kind, variant: variant)
                cache[key] = image
                return image
        }
    }
}


enum BuiltInMasks {
    /// Dark gradient scrim (from the bottom, the left or the right edge, depending on the
    /// orientation) plus soft plates behind logos and scores.
    static func draw(kind: TemplateKind, variant: TemplateVariant) -> UIImage {
        let size   = variant.format.size
        let format = UIGraphicsImageRendererFormat()
        format.scale  = 1
        format.opaque = false

        // The gradient is black unless the user chose a color
        let base: UIColor = variant.overlayHex.map { (hex: String) -> UIColor in UIColor(Color(hex: hex)) } ?? UIColor.black

        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let cg = ctx.cgContext

            if kind == .gameDay {
                let colors = [base.withAlphaComponent(0.40 * variant.dim).cgColor,
                              base.withAlphaComponent(0.80 * variant.dim).cgColor] as CFArray
                if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                    cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size.height), options: [])
                }
                return
            }

            // Strong at the edge where the scores sit, fading out towards the photo
            let edge  : CGPoint
            let inner : CGPoint
            switch variant.orientation {
                case .horizontal    :
                    edge  = CGPoint(x: 0, y: size.height)
                    inner = CGPoint(x: 0, y: size.height * 0.45)
                case .horizontalTop :
                    edge  = CGPoint(x: 0, y: 0)
                    inner = CGPoint(x: 0, y: size.height * 0.55)
                case .verticalLeft  :
                    edge  = CGPoint(x: 0, y: 0)
                    inner = CGPoint(x: size.width * 0.55, y: 0)
                case .verticalRight :
                    edge  = CGPoint(x: size.width, y: 0)
                    inner = CGPoint(x: size.width * 0.45, y: 0)
            }
            let colors = [base.withAlphaComponent(0.85 * variant.dim).cgColor,
                          base.withAlphaComponent(0.0).cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(gradient, start: edge, end: inner, options: [])
            }

            // Plates behind logos and scores
            UIColor.white.withAlphaComponent(0.14).setFill()
            for slot in variant.slots where slot.kind.isLogo || (slot.kind.isScore && slot.style.boxHex == nil) {
                let r     = slot.rect.rect(in: size)
                // Score plates hug the digits (the slot is taller than the digits), so the title can sit close
                let plate = slot.kind.isScore ? r.insetBy(dx: -size.width * 0.012, dy: r.height * 0.12)
                                              : r.insetBy(dx: -size.width * 0.012, dy: -size.width * 0.012)
                UIBezierPath(roundedRect: plate, cornerRadius: size.width * 0.03).fill()
            }
        }
    }
}
