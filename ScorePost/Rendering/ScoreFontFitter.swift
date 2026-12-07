//
//  ScoreFontFitter.swift
//  ScorePost
//
//  Both scores must be drawn with the SAME font size. The size is the largest one at
//  which the widest score (e.g. "108" next to "88") still fits into its slot.
//

import UIKit


enum ScoreFontFitter {

    /// Largest font size (at most `maxSize`) at which `text` plus its outline fits into `width`.
    static func fittingSize(text: String, fontName: String, maxSize: CGFloat, width: CGFloat, strokeFraction: CGFloat) -> CGFloat {
        let reference: CGFloat = 100
        let measured = (text as NSString).size(withAttributes: [.font: uiFont(fontName, size: reference)]).width
        guard measured > 0 else { return maxSize }

        // Text width grows linearly with the font size: w(size) = size * measured / reference.
        // The outline adds `strokeFraction * size` on each side, so:
        //   size * (measured / reference + 2 * strokeFraction) <= width
        let perPoint = measured / reference + 2 * strokeFraction
        let fitted   = width / perPoint * 0.97          // small safety margin for metric differences
        return min(maxSize, fitted)
    }

    /// UIKit twin of `Font.scorePost`, used only for measuring.
    private static func uiFont(_ name: String, size: CGFloat) -> UIFont {
        if !name.isEmpty, let font = UIFont(name: name, size: size) { return font }
        var font = UIFont.systemFont(ofSize: size, weight: .heavy)
        if let rounded = font.fontDescriptor.withDesign(.rounded) {
            font = UIFont(descriptor: rounded, size: size)
        }
        if let italic = font.fontDescriptor.withSymbolicTraits(.traitItalic) {
            font = UIFont(descriptor: italic, size: size)
        }
        return font
    }
}
