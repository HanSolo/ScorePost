//
//  TeamNameLogo.swift
//  ScorePost
//
//  A team without a logo shows its name where the logo would be: broken into up to three lines of one
//  common size, so that the name is as large as the logo area allows.
//

import SwiftUI


struct TeamNameLogo: View {
    let name     : String
    let fontName : String
    let fill     : Color
    let stroke   : Color?
    let size     : CGSize

    /// A split of the words into lines with the font size at which all lines fit.
    private struct Split {
        let lines    : [String]
        let fontSize : CGFloat
    }

    /// The best split of the name into one to three lines (largest common font size).
    private var best: Split {
        let words: [String] = name.split(separator: " ").map { String($0) }
        guard !words.isEmpty, size.width > 1, size.height > 1 else { return Split(lines: [name], fontSize: 10) }

        var candidates: [[String]] = [[words.joined(separator: " ")]]
        if words.count >= 2 {
            for a in 1..<words.count {
                let first: String  = words[0..<a].joined(separator: " ")
                let second: String = words[a...].joined(separator: " ")
                candidates.append([first, second])
            }
        }
        if words.count >= 3 {
            for a in 1..<(words.count - 1) {
                for b in (a + 1)..<words.count {
                    let l1: String = words[0..<a].joined(separator: " ")
                    let l2: String = words[a..<b].joined(separator: " ")
                    let l3: String = words[b...].joined(separator: " ")
                    candidates.append([l1, l2, l3])
                }
            }
        }

        var result: Split = Split(lines: candidates[0], fontSize: 1)
        for lines in candidates {
            let fontSize: CGFloat = fittingSize(lines)
            if fontSize > result.fontSize * 1.001 { result = Split(lines: lines, fontSize: fontSize) }
        }
        return result
    }

    private func fittingSize(_ lines: [String]) -> CGFloat {
        let reference: CGFloat = 100
        let lineHeight: CGFloat = size.height / CGFloat(lines.count)
        var fontSize: CGFloat = lineHeight * 0.85
        for line in lines {
            let width: CGFloat = ScoreFontFitter.textWidth(text: line, fontName: fontName, size: reference)
            if width > 0 { fontSize = min(fontSize, size.width * 0.96 * reference / width) }
        }
        return fontSize
    }

    var body: some View {
        let split: Split = best
        let lineHeight: CGFloat = size.height / CGFloat(split.lines.count)
        VStack(spacing: 0) {
            ForEach(Array(split.lines.enumerated()), id: \.offset) { (_: Int, line: String) in
                OutlinedText(text: line, fontName: fontName, fontSize: split.fontSize, fill: fill,
                             stroke: stroke, strokeWidth: stroke == nil ? 0 : split.fontSize * 0.05,
                             size: CGSize(width: size.width, height: lineHeight), shrinkToFit: false)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}
