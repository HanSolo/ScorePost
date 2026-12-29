//
//  OutlinedText.swift
//  ScorePost
//
//  Text with a border, or only the outline of the letters (hollow). The outline is centered on the contour of the letters (half of it inside, half outside),
//  so the letters keep their shape and the gaps and holes of the digits stay open. SwiftUI cannot stroke text,
//  so the letters are turned into a vector path with Core Text, filled first and stroked on top. The result stays
//  vector-sharp at any export scale.
//

import SwiftUI
import CoreText


struct OutlinedText: View {
    let text        : String
    let fontName    : String
    let fontSize    : CGFloat
    let fill        : Color
    let stroke      : Color?
    let strokeWidth : CGFloat
    let size        : CGSize
    /// true: text may shrink to fit the width and the height. false: `fontSize` is used exactly as given.
    var shrinkToFit : Bool = true
    /// Extra space between the letters in points.
    var tracking    : CGFloat = 0
    /// Vertical gradient in the fill: how far the light (top) and dark (bottom) ends move from the fill color. nil = plain.
    var gradientAmount: Double? = nil
    /// true: no fill, only the line, drawn in the `fill` color and as wide as `strokeWidth` says (the "Outlined" style).
    var hollow      : Bool = false

    /// The stroke is centered, so only half of its width lies outside the letters. This factor makes the line wider
    /// than the old outside outline of the same setting, so both halves together look about as strong.
    static let centeredFactor: CGFloat = 1.5

    var body: some View {
        let layout: GlyphLayout = GlyphLayout.make(text: text, fontName: fontName, fontSize: fontSize,
                                                   tracking: tracking, box: size, shrinkToFit: shrinkToFit)
        ZStack {
            if hollow {
                layout.path
                    .stroke(fill, style: StrokeStyle(lineWidth: max(1.5, strokeWidth * Self.centeredFactor),
                                                     lineCap: .round, lineJoin: .round))
                    .frame(width: size.width, height: size.height)
            } else {
                fillView(layout)
                if let stroke, strokeWidth > 0.5 {
                    layout.path
                        .stroke(stroke, style: StrokeStyle(lineWidth: strokeWidth * Self.centeredFactor,
                                                           lineCap: .round, lineJoin: .round))
                        .frame(width: size.width, height: size.height)
                }
            }
        }
        .frame(width: size.width, height: size.height)
    }

    @ViewBuilder
    private func fillView(_ layout: GlyphLayout) -> some View {
        if let amount = gradientAmount {
            // Light - fill color - dark from the top of the digits to the baseline
            let height: CGFloat = max(size.height, 1)
            let top: CGFloat = min(max(layout.capTop / height, 0), 0.98)
            let bottom: CGFloat = min(max(layout.baseline / height, top + 0.01), 1.0)
            let light: Color = fill.blended(with: .white, amount: amount)
            let dark: Color = fill.blended(with: .black, amount: amount)
            let stops: [Gradient.Stop] = [Gradient.Stop(color: light, location: top),
                                          Gradient.Stop(color: fill, location: (top + bottom) / 2),
                                          Gradient.Stop(color: dark, location: bottom)]
            layout.path
                .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
                .frame(width: size.width, height: size.height)
        } else {
            layout.path
                .fill(fill)
                .frame(width: size.width, height: size.height)
        }
    }
}


/// The letters of a text as one path, placed in a box like `Text` would place a single centered line.
struct GlyphLayout {
    var path     : Path
    /// y of the top of the capitals and of the baseline, in the box.
    var capTop   : CGFloat
    var baseline : CGFloat

    static func make(text: String, fontName: String, fontSize: CGFloat, tracking: CGFloat,
                     box: CGSize, shrinkToFit: Bool) -> GlyphLayout {
        // The same font as everywhere else (measuring, outlined digits), so all of them look alike
        let font: UIFont = ScoreFontFitter.uiFont(fontName, size: fontSize)

        let attributes: [NSAttributedString.Key: Any] = [.font: font, .kern: tracking]
        let line: CTLine = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        var ascent: CGFloat = 0
        var descent: CGFloat = 0
        var leading: CGFloat = 0
        let width: CGFloat = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let lineHeight: CGFloat = max(font.ascender - font.descender, 1)

        // Like Text with minimumScaleFactor: shrink so that the line fits the width and the height of the box
        var scale: CGFloat = 1
        if shrinkToFit {
            if width > box.width, width > 0 { scale = box.width / width }
            if lineHeight > box.height, box.height > 0 { scale = min(scale, box.height / lineHeight) }
            scale = max(scale, 0.2)
        }

        let glyphs: CGMutablePath = CGMutablePath()
        let runs: [CTRun] = (CTLineGetGlyphRuns(line) as? [CTRun]) ?? []
        for run in runs {
            let count: Int = CTRunGetGlyphCount(run)
            if count == 0 { continue }
            var ids: [CGGlyph] = [CGGlyph](repeating: 0, count: count)
            var positions: [CGPoint] = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &ids)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            let runAttributes: NSDictionary = CTRunGetAttributes(run) as NSDictionary
            guard let fontValue = runAttributes[kCTFontAttributeName as String] else { continue }
            let runFont: CTFont = fontValue as! CTFont
            for index in 0..<count {
                guard let outline = CTFontCreatePathForGlyph(runFont, ids[index], nil) else { continue }
                glyphs.addPath(outline, transform: CGAffineTransform(translationX: positions[index].x, y: positions[index].y))
            }
        }

        // Font space (y up, baseline at 0) -> box (y down): scale, flip, centered like a line of Text
        let boxTop: CGFloat = (box.height - lineHeight * scale) / 2
        let baseline: CGFloat = boxTop + font.ascender * scale
        let left: CGFloat = (box.width - width * scale) / 2
        var matrix: CGAffineTransform = CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: left, ty: baseline)
        let placed: CGPath = glyphs.copy(using: &matrix) ?? glyphs
        // Overlapping contours (many fonts have them) are merged, otherwise the stroke would show inside the letters
        let merged: Path = Path(placed).normalized(eoFill: false)
        return GlyphLayout(path: merged, capTop: baseline - font.capHeight * scale, baseline: baseline)
    }
}
