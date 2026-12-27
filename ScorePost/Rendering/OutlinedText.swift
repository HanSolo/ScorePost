//
//  OutlinedText.swift
//  ScorePost
//
//  SwiftUI cannot stroke text natively. The outline is faked with copies of the text
//  offset around a circle, which stays vector-sharp at any export scale.
//

import SwiftUI


struct OutlinedText: View {
    let text        : String
    let fontName    : String
    let fontSize    : CGFloat
    let fill        : Color
    let stroke      : Color?
    let strokeWidth : CGFloat
    let size        : CGSize
    /// true: text may shrink to fit the width. false: `fontSize` is used exactly as given.
    var shrinkToFit : Bool = true
    /// Extra space between the letters in points.
    var tracking    : CGFloat = 0
    /// Vertical gradient in the fill: how far the light (top) and dark (bottom) ends move from the fill color. nil = plain.
    var gradientAmount: Double? = nil

    private let copies = 16

    var body: some View {
        ZStack {
            if let stroke, strokeWidth > 0.5 {
                ForEach(0..<copies, id: \.self) { i in
                    let angle = Double(i) / Double(copies) * 2.0 * Double.pi
                    label
                        .foregroundStyle(stroke)
                        .offset(x: CGFloat(cos(angle)) * strokeWidth,
                                y: CGFloat(sin(angle)) * strokeWidth)
                }
            }
            if let amount = gradientAmount {
                gradientFill(amount)
            } else {
                label.foregroundStyle(fill)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// The digits filled with light - fill color - dark from the top of the digits to the baseline.
    private func gradientFill(_ amount: Double) -> some View {
        let font: UIFont = fontName.isEmpty ? UIFont.systemFont(ofSize: fontSize, weight: .heavy)
                                            : (UIFont(name: fontName, size: fontSize) ?? UIFont.systemFont(ofSize: fontSize, weight: .heavy))
        let lineHeight: CGFloat = max(font.ascender - font.descender, 1)
        let boxTop: CGFloat = (size.height - lineHeight) / 2
        let top: CGFloat = min(max((boxTop + font.ascender - font.capHeight) / max(size.height, 1), 0), 0.98)
        let bottom: CGFloat = min(max((boxTop + font.ascender) / max(size.height, 1), top + 0.01), 1.0)
        let light: Color = fill.blended(with: .white, amount: amount)
        let dark: Color = fill.blended(with: .black, amount: amount)
        let stops: [Gradient.Stop] = [Gradient.Stop(color: light, location: top),
                                      Gradient.Stop(color: fill, location: (top + bottom) / 2),
                                      Gradient.Stop(color: dark, location: bottom)]
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            .frame(width: size.width, height: size.height)
            .mask(label)
    }

    @ViewBuilder
    private var label: some View {
        if shrinkToFit {
            Text(text)
                .font(.scorePost(fontName, size: fontSize))
                .tracking(tracking)
                .lineLimit(1)
                .minimumScaleFactor(0.2)
                .frame(width: size.width, height: size.height)
        } else {
            // Exact font size (used for the scores, which share one size): never shrink or truncate.
            Text(text)
                .font(.scorePost(fontName, size: fontSize))
                .tracking(tracking)
                .lineLimit(1)
                .fixedSize()
                .frame(width: size.width, height: size.height)
        }
    }
}
