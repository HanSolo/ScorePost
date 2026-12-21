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
            label.foregroundStyle(fill)
        }
        .frame(width: size.width, height: size.height)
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
