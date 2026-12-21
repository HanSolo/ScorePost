//
//  HollowText.swift
//  ScorePost
//
//  Text drawn as an outline only (no fill), for example the losing score. Built from the real glyph
//  outlines, so it stays vector-sharp at any export scale.
//

import SwiftUI
import CoreText


/// The glyph outlines of one line of text, centered in the rect like a normal `Text` would be.
struct GlyphOutline: Shape {
    let text     : String
    let fontName : String
    let fontSize : CGFloat
    /// Extra space between the letters in points.
    var tracking : CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let font: UIFont = ScoreFontFitter.uiFont(fontName, size: fontSize)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .kern: tracking]
        let line: CTLine = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))

        var ascent : CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width  : CGFloat = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))

        // Glyph paths are y-up; the origin is the baseline at the left edge of the line.
        let glyphs = CGMutablePath()
        let runs: [CTRun] = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
        for run in runs {
            let runAttributes = CTRunGetAttributes(run) as NSDictionary
            guard let runFontValue = runAttributes[kCTFontAttributeName] else { continue }
            let runFont = runFontValue as! CTFont
            let count   = CTRunGetGlyphCount(run)
            var ids       = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &ids)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for i in 0..<count {
                if let glyph = CTFontCreatePathForGlyph(runFont, ids[i], nil) {
                    glyphs.addPath(glyph, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
                }
            }
        }

        // Flip to y-down and place the line box centered in the rect (as Text does)
        let baselineY: CGFloat = rect.midY + (ascent - descent) / 2
        var transform = CGAffineTransform(translationX: rect.midX - width / 2, y: baselineY).scaledBy(x: 1, y: -1)
        return Path(glyphs.copy(using: &transform) ?? glyphs)
    }
}


/// Score digits as an outline in one color.
struct HollowText: View {
    let text     : String
    let fontName : String
    let fontSize : CGFloat
    let color    : Color
    let size     : CGSize
    var tracking : CGFloat = 0

    var body: some View {
        GlyphOutline(text: text, fontName: fontName, fontSize: fontSize, tracking: tracking)
            .stroke(color, style: StrokeStyle(lineWidth: max(1.5, fontSize * 0.045), lineJoin: .round))
            .frame(width: size.width, height: size.height)
    }
}
