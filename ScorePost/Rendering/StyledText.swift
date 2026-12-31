//
//  StyledText.swift
//  ScorePost
//
//  The extended text drawing of the Game Day post: plate behind the text, letter spacing, icon, lines at the
//  sides, shadow and a two-colored title. Texts without such options keep using OutlinedText directly.
//  The text is measured and shrunk here (not by SwiftUI), so the plate can hug it exactly.
//

import SwiftUI


/// A rectangle or parallelogram (slanted edges), or a pill.
struct PlateShape: Shape {
    /// Slant as a fraction of the height.
    var skew : CGFloat
    var pill : Bool

    func path(in rect: CGRect) -> Path {
        if pill { return Capsule().path(in: rect) }
        let s: CGFloat = min(max(skew, 0), 0.6) * rect.height
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + s, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX - s, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}


struct StyledText: View {
    let text           : String
    let fontName       : String
    /// Font size before shrinking.
    let fontSize       : CGFloat
    let fill           : Color
    let stroke         : Color?
    let strokeFraction : CGFloat
    /// Draw the letters as an outline without fill.
    let hollow         : Bool
    let item           : ItemStyle
    /// The frame of the slot.
    let size           : CGSize
    /// Where the content sits in the frame.
    var alignment      : TextAlign = .center
    /// Gradient in the letters (nil = plain fill).
    var gradientAmount : Double? = nil

    private struct Piece {
        var text   : String
        var color  : Color
        var hollow : Bool
    }

    private var pieces: [Piece] {
        let words: [String] = text.split(separator: " ").map { (word: Substring) -> String in String(word) }
        if (item.fill2Hex != nil || item.outline2 == true), words.count >= 2, let last = words.last {
            let head: String   = words.dropLast().joined(separator: " ")
            let color2: Color  = item.fill2Hex.map { (hex: String) -> Color in Color(hex: hex) } ?? fill
            return [Piece(text: head, color: fill, hollow: hollow),
                    Piece(text: last, color: color2, hollow: hollow || item.outline2 == true)]
        }
        return [Piece(text: text, color: fill, hollow: hollow)]
    }

    var body: some View {
        let list: [Piece]  = pieces
        let tracking: CGFloat = CGFloat(item.tracking ?? 0)
        let hasPlate: Bool = item.plateHex != nil
        let iconName: String = item.icon ?? ""
        let hasIcon: Bool = !iconName.isEmpty
        let rules: Bool = item.rules == true

        // Everything is linear in the font size, so measure once at `fontSize` and scale
        var natural: CGFloat = 0
        var widths: [CGFloat] = []
        for piece in list {
            let w: CGFloat = ScoreFontFitter.textWidth(text: piece.text, fontName: fontName, size: fontSize)
                           + tracking * fontSize * CGFloat(piece.text.count)
                           + fontSize * strokeFraction * 2
            widths.append(w)
            natural += w
        }
        let spaceW: CGFloat = fontSize * 0.28
        natural += spaceW * CGFloat(max(0, list.count - 1))
        let iconW: CGFloat = hasIcon ? fontSize * 1.25 : 0
        let padX: CGFloat = hasPlate ? fontSize * 0.5 : 0
        let rulesReserve: CGFloat = rules ? size.width * 0.30 : 0
        let total: CGFloat = natural + iconW + 2 * padX
        let room: CGFloat = max(10, size.width - rulesReserve)
        let factor: CGFloat = total > room && total > 0 ? room / total : 1
        let fs: CGFloat = fontSize * factor

        let contentW: CGFloat = (natural + iconW) * factor
        let plateH: CGFloat = fs * 1.3
        let plateW: CGFloat
        if item.plateWide == true {
            plateW = room
        } else if item.pill == true {
            plateW = max(contentW + 2 * padX * factor, plateH)
        } else {
            plateW = contentW + 2 * padX * factor
        }
        let plateColor: Color = Color(hex: item.plateHex ?? "#000000").opacity(item.plateOpacity ?? 1.0)

        return HStack(spacing: 0) {
            if rules { ruleLine(fs) }
            ZStack {
                if hasPlate {
                    PlateShape(skew: CGFloat(item.skew ?? 0), pill: item.pill == true)
                        .fill(plateColor)
                        .overlay {
                            if let border = item.plateBorderHex {
                                PlateShape(skew: CGFloat(item.skew ?? 0), pill: item.pill == true)
                                    .stroke(Color(hex: border), lineWidth: max(2, fs * 0.06))
                            }
                        }
                        .frame(width: plateW, height: plateH)
                }
                HStack(spacing: 0) {
                    if hasIcon && item.iconAfter != true {
                        iconView(iconName, fontSize: fs)
                            .frame(width: iconW * factor, height: plateH)
                    }
                    HStack(spacing: spaceW * factor) {
                        ForEach(0..<list.count, id: \.self) { (index: Int) in
                            pieceView(list[index], width: widths[index] * factor, fontSize: fs, tracking: tracking, height: plateH)
                        }
                    }
                    if hasIcon && item.iconAfter == true {
                        iconView(iconName, fontSize: fs)
                            .frame(width: iconW * factor, height: plateH)
                    }
                }
            }
            .frame(width: plateW, height: plateH)
            .shadow(color: item.shadow == true ? Color.black.opacity(0.55) : Color.clear,
                    radius: item.shadow == true ? fs * 0.12 : 0, x: 0, y: item.shadow == true ? fs * 0.06 : 0)
            if rules { ruleLine(fs) }
        }
        .frame(width: size.width, height: size.height, alignment: alignment.frameAlignment)
    }

    /// An SF Symbol, or an own icon ("icon:<id>"), which takes the text color unless it keeps its own colors.
    @ViewBuilder
    private func iconView(_ name: String, fontSize fs: CGFloat) -> some View {
        if let id = IconItem.id(fromReference: name) {
            if let image = LogoStore.shared.image(named: IconItem.fileName(for: id)) {
                if item.iconOriginal == true {
                    Image(uiImage: image).resizable().scaledToFit().frame(width: fs * 0.9, height: fs * 0.9)
                } else {
                    Image(uiImage: image.withRenderingMode(.alwaysTemplate)).resizable().scaledToFit()
                        .foregroundStyle(fill)
                        .frame(width: fs * 0.9, height: fs * 0.9)
                }
            } else {
                Color.clear.frame(width: fs * 0.9, height: fs * 0.9)
            }
        } else {
            Image(systemName: name)
                .font(.system(size: fs * 0.9, weight: .bold))
                .foregroundStyle(fill)
        }
    }

    private func ruleLine(_ fs: CGFloat) -> some View {
        Rectangle()
            .fill(fill)
            .frame(height: max(2, fs * 0.05))
            .frame(maxWidth: .infinity)
            .padding(.horizontal, fs * 0.4)
    }

    @ViewBuilder
    private func pieceView(_ piece: Piece, width: CGFloat, fontSize fs: CGFloat, tracking: CGFloat, height: CGFloat) -> some View {
        OutlinedText(text: piece.text, fontName: fontName, fontSize: fs, fill: piece.color, stroke: stroke,
                     strokeWidth: fs * strokeFraction, size: CGSize(width: width, height: height),
                     shrinkToFit: false, tracking: tracking * fs,
                     gradientAmount: piece.hollow ? nil : gradientAmount, hollow: piece.hollow)
    }
}
