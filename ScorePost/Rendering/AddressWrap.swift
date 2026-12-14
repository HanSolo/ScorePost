//
//  AddressWrap.swift
//  ScorePost
//
//  A long address that would have to shrink a lot to fit on one line is shown on two centered rows instead.
//

import UIKit


nonisolated enum AddressWrap {

    /// Splits the text into two balanced rows, preferably after a comma. nil if it cannot be split.
    static func split(_ text: String) -> (String, String)? {
        let chars: [Character] = Array(text)
        var best: (first: String, second: String, score: Double)?

        for i in chars.indices where chars[i] == " " {
            var first : String = String(chars[..<i]).trimmingCharacters(in: .whitespaces)
            let second: String = String(chars[(i + 1)...]).trimmingCharacters(in: .whitespaces)
            guard !first.isEmpty, !second.isEmpty else { continue }

            // A separator on its own at the end of the first row is dropped ("Hall · Street" -> "Hall" / "Street")
            if let last = first.last, "·-|".contains(last) {
                first = String(first.dropLast()).trimmingCharacters(in: .whitespaces)
                if first.isEmpty { continue }
            }
            var score: Double = Double(abs(first.count - second.count))
            if first.hasSuffix(",") { score -= 4 }                    // a comma is the natural break
            if best == nil || score < best!.score { best = (first, second, score) }
        }
        guard let best else { return nil }
        return (best.first, best.second)
    }

    /// True if the one-line text would have to shrink below 70 % of the wanted size to fit the width.
    @MainActor
    static func needsTwoLines(text: String, fontName: String, fontSize: CGFloat, width: CGFloat) -> Bool {
        guard !text.isEmpty, fontSize > 0, width > 0 else { return false }
        let natural: CGFloat = ScoreFontFitter.textWidth(text: text, fontName: fontName, size: fontSize)
        return natural > 0 && width / natural < 0.7 && split(text) != nil
    }
}
