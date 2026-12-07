//
//  CanvasFormat.swift
//  ScorePost
//

import Foundation
import CoreGraphics


/// Output formats. The pixel size is the real export size (1080 px wide).
nonisolated enum CanvasFormat: String, Codable, CaseIterable, Identifiable {
    case portrait4x5
    case portrait3x4
    case square
    case landscape
    case story

    var id: String { rawValue }

    var size: CGSize {
        switch self {
            case .portrait4x5 : return CGSize(width: 1080, height: 1350)
            case .portrait3x4 : return CGSize(width: 1080, height: 1440)
            case .square      : return CGSize(width: 1080, height: 1080)
            case .landscape   : return CGSize(width: 1080, height: 566)
            case .story       : return CGSize(width: 1080, height: 1920)
        }
    }

    var title: String {
        switch self {
            case .portrait4x5 : return "Portrait 4:5 (1080×1350)"
            case .portrait3x4 : return "Portrait 3:4 (1080×1440)"
            case .square      : return "Square 1:1 (1080×1080)"
            case .landscape   : return "Landscape 1.91:1 (1080×566)"
            case .story       : return "Story 9:16 (1080×1920)"
        }
    }

    /// Instagram's profile grid previews posts at 3:4. If this canvas is wider than 3:4,
    /// the grid crops the sides; this is the width that stays visible there.
    var gridCropWidth: CGFloat? {
        let crop = size.height * 0.75
        return crop < size.width - 0.5 ? crop : nil
    }
}
