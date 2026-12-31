//
//  CanvasView.swift
//  ScorePost
//
//  The single source of truth for what an image looks like. It is laid out at the
//  real pixel size of the chosen format (1 point = 1 pixel). The preview scales it
//  down, the export renders it with ImageRenderer, so both always match.
//
//  Layers (bottom to top): photo, mask, slots (logos, scores, texts).
//

import SwiftUI


struct CanvasView: View {
    let project: EditorProject

    var body: some View {
        let size = project.format.size

        ZStack(alignment: .topLeading) {
            background

            if !project.showOriginal, let variant = project.variant {
                // The colored gradient of the built-in overlay is part of that overlay. With another overlay (or none)
                // it is drawn here, between the photo and the overlay
                if variant.mask != .generated, let hex = variant.overlayHex {
                    ColorScrim(hex: hex, kind: project.template.kind, orientation: variant.orientation, dim: variant.dim)
                        .frame(width: size.width, height: size.height)
                        .allowsHitTesting(false)
                }
                if let mask = MaskProvider.image(for: project.template, variant: variant) {
                    Image(uiImage: mask)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                }

                let scoreFontSize = sharedScoreFontSize(for: variant, canvas: size)
                let scoreBoxSize  = scoreBoxSize(for: variant, canvas: size, fontSize: scoreFontSize)
                let nameFontSize  = sharedNameFontSize(for: variant, canvas: size)
                let statValueSize = sharedStatFontSize(for: variant, canvas: size, values: true)
                let statLabelSize = sharedStatFontSize(for: variant, canvas: size, values: false)
                let nameShrink    = playerNameShrink(for: variant, canvas: size)
                ForEach(variant.slots) { slot in
                    SlotView(slot: slot, project: project, canvas: size, scoreFontSize: scoreFontSize,
                             scoreBoxSize: scoreBoxSize, nameFontSize: nameFontSize,
                             statValueSize: statValueSize, statLabelSize: statLabelSize, nameShrink: nameShrink)
                }
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .clipped()
    }

    /// One font size for both scores: the smallest size at which every score fits every score slot.
    /// With 108 : 88 both are drawn at the size 108 needs, so the digits look identical.
    private func sharedScoreFontSize(for variant: TemplateVariant, canvas: CGSize) -> CGFloat? {
        let slots = variant.slots.filter { $0.kind.isScore }
        guard !slots.isEmpty else { return nil }
        let scores = ["\(project.homeScore)", "\(project.awayScore)"]
        var best   = CGFloat.greatestFiniteMagnitude
        for slot in slots {
            let r = slot.rect.rect(in: canvas)
            for score in scores {
                best = min(best, ScoreFontFitter.fittingSize(text           : score,
                                                             fontName       : project.scoreFontName,
                                                             maxSize        : r.height * slot.style.fontScale,
                                                             width          : r.width * (slot.style.boxHex == nil ? 1 : ScoreBoxMetrics.widthFactor),
                                                             strokeFraction : slot.style.strokeWidth))
            }
        }
        return best
    }

    /// First and last name of the player post are each shrunk to the width of their frame. Left alone, the longer
    /// name would shrink and the shorter one would not, so the ratio between them changed with the frame
    /// (e.g. with another overlay). Here the stronger shrink is applied to both, so the ratio stays as set.
    private func playerNameShrink(for variant: TemplateVariant, canvas: CGSize) -> CGFloat {
        var shrink: CGFloat = 1
        for slot in variant.slots where slot.kind == .firstName || slot.kind == .lastName {
            let raw: String = project.player.text(for: slot.kind)
            guard !raw.isEmpty else { continue }
            let string: String = slot.style.item?.uppercase == true ? raw.uppercased() : raw
            let r: CGRect = slot.rect.rect(in: canvas)
            let nominal: CGFloat = r.height * CGFloat(slot.style.fontScale)
            guard nominal > 0 else { continue }
            let fitted: CGFloat = ScoreFontFitter.fittingSize(text: string, fontName: project.fontName(for: slot.kind),
                                                              maxSize: nominal, width: r.width,
                                                              strokeFraction: slot.style.strokeWidth)
            shrink = min(shrink, fitted / nominal)
        }
        return max(shrink, 0.05)
    }

    /// One font size for all statistic values (or all labels) of the player post: the size at which the
    /// widest text still fits its block, so every block looks the same.
    private func sharedStatFontSize(for variant: TemplateVariant, canvas: CGSize, values: Bool) -> CGFloat? {
        let slots: [Slot] = variant.slots.filter { (slot: Slot) -> Bool in values ? slot.kind.isStatValue : slot.kind.isStatLabel }
        guard !slots.isEmpty else { return nil }
        var best: CGFloat = CGFloat.greatestFiniteMagnitude
        for slot in slots {
            let string: String = project.player.text(for: slot.kind)
            guard !string.isEmpty else { continue }
            let r: CGRect = slot.rect.rect(in: canvas)
            let fontName: String = project.fontName(for: slot.kind)
            let fitted: CGFloat = ScoreFontFitter.fittingSize(text: string, fontName: fontName,
                                                              maxSize: r.height * CGFloat(slot.style.fontScale),
                                                              width: r.width, strokeFraction: slot.style.strokeWidth)
            best = min(best, fitted)
        }
        return best == CGFloat.greatestFiniteMagnitude ? nil : best
    }

    /// One font size for both team names (Game Day): the size at which the longer name fits, so the shorter
    /// name is not drawn bigger. Letter spacing, plate padding, icon and side lines are taken into account.
    private func sharedNameFontSize(for variant: TemplateVariant, canvas: CGSize) -> CGFloat? {
        let slots: [Slot] = variant.slots.filter { (slot: Slot) -> Bool in slot.kind == .homeName || slot.kind == .awayName }
        guard !slots.isEmpty else { return nil }
        let reference: CGFloat = 100
        var best: CGFloat = CGFloat.greatestFiniteMagnitude
        for slot in slots {
            let item: ItemStyle = slot.style.item ?? ItemStyle()
            let raw: String = slot.kind == .homeName ? (project.homeTeam?.name ?? "") : (project.awayTeam?.name ?? "")
            let string: String = item.uppercase == true ? raw.uppercased() : raw
            let r: CGRect = slot.rect.rect(in: canvas)
            let maxSize: CGFloat = r.height * CGFloat(slot.style.fontScale)
            guard !string.isEmpty else { continue }
            var wide: CGFloat = ScoreFontFitter.textWidth(text: string, fontName: project.fontName(for: slot.kind), size: reference)
            wide += CGFloat(item.tracking ?? 0) * reference * CGFloat(string.count)
            wide += reference * CGFloat(slot.style.strokeWidth) * 2
            if item.plateHex != nil { wide += reference }                  // plate padding
            if let icon = item.icon, !icon.isEmpty { wide += reference * 1.25 }
            let room: CGFloat = item.rules == true ? r.width * 0.7 : r.width
            guard wide > 0 else { continue }
            best = min(best, maxSize, room / wide * reference * 0.97)
        }
        return best == CGFloat.greatestFiniteMagnitude ? nil : best
    }

    /// Size of the colored box behind each score (the same for both), or nil if the scores have no box.
    private func scoreBoxSize(for variant: TemplateVariant, canvas: CGSize, fontSize: CGFloat?) -> CGSize? {
        guard let fontSize,
              let slot = variant.slots.first(where: { $0.kind.isScore && $0.style.boxHex != nil }) else { return nil }
        let r      = slot.rect.rect(in: canvas)
        let scores = ["\(project.homeScore)", "\(project.awayScore)"]
        let widest = scores.map { ScoreFontFitter.textWidth(text: $0, fontName: project.scoreFontName, size: fontSize) }.max() ?? 0
        return CGSize(width : min(widest + fontSize * ScoreBoxMetrics.paddingX, r.width),
                      height: min(fontSize * ScoreBoxMetrics.heightFactor, r.height))
    }

    @ViewBuilder
    private var background: some View {
        if let photo = project.photo, let frame = project.photoFrame {
            // Photo look: black and white and/or a color tint (blend mode "color" keeps the brightness of the photo)
            let canvas: CGSize = project.format.size
            // Zoomed out: the photo does not cover the canvas, a blurred, darkened copy fills the rest
            let covers: Bool = frame.minX <= 0.5 && frame.minY <= 0.5
                            && frame.maxX >= canvas.width - 0.5 && frame.maxY >= canvas.height - 0.5
            ZStack(alignment: .topLeading) {
                if !covers {
                    Image(uiImage: photo)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(1.2)
                        .saturation(project.photoMono ? 0 : 1)
                        .frame(width: canvas.width, height: canvas.height)
                        .blur(radius: 60)
                        .overlay(Color.black.opacity(0.35))
                        .clipped()
                }
                // Brightness: a second copy added on top doubles the light (+1 = one stop), blacks stay black.
                // Darker: a black layer. Contrast and black and white work on the result.
                let brightness: Double = project.photoBrightness
                ZStack {
                    Image(uiImage: photo)
                        .resizable()
                    if brightness > 0 {
                        Image(uiImage: photo)
                            .resizable()
                            .opacity(brightness)
                            .blendMode(.plusLighter)
                    } else if brightness < 0 {
                        Color.black.opacity(-brightness * 0.7)
                    }
                }
                .compositingGroup()
                .saturation(project.photoMono ? 0 : 1)
                .contrast(1 + 0.5 * project.photoContrast)
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
                if let hex = project.photoTintHex {
                    Rectangle()
                        .fill(Color(hex: hex))
                        .frame(width: canvas.width, height: canvas.height)
                        .opacity(project.photoTintAmount)
                        .blendMode(.color)
                }
            }
            .frame(width: canvas.width, height: canvas.height, alignment: .topLeading)
            .compositingGroup()
        } else {
            LinearGradient(colors: [Color(hex: "#1B2A41"), Color(hex: "#0C1220")], startPoint: .top, endPoint: .bottom)
        }
    }
}


private struct SlotView: View {
    let slot          : Slot
    let project       : EditorProject
    let canvas        : CGSize
    /// Shared size for home and away score (nil if the template has no scores).
    let scoreFontSize : CGFloat?
    /// Size of the box behind each score (nil = no box).
    let scoreBoxSize  : CGSize?
    /// Shared size of the two team names (nil = no names).
    var nameFontSize  : CGFloat? = nil
    /// Shared sizes of the statistic values and labels (player post).
    var statValueSize : CGFloat? = nil
    var statLabelSize : CGFloat? = nil
    /// Shrink factor shared by first and last name (player post), so both keep their size ratio (1 = no shrink).
    var nameShrink    : CGFloat = 1

    var body: some View {
        let r = slot.rect.rect(in: canvas)
        let turns: Int = ((slot.style.turns ?? 0) % 4 + 4) % 4
        // A quarter turn: the text is laid out in the turned frame (long side horizontal), then rotated around its center
        let layout: CGRect = turns % 2 == 1 ? CGRect(x: 0, y: 0, width: r.height, height: r.width) : r
        ZStack {
            if slot.kind.isScore, let hex = slot.style.boxHex, let box = scoreBoxSize {
                Rectangle()
                    .fill(Color(hex: hex))
                    .frame(width: box.width, height: box.height)
            }
            if turns == 0 {
                content(r)
            } else {
                content(layout)
                    .frame(width: layout.width, height: layout.height)
                    .rotationEffect(.degrees(Double(turns) * 90.0))
            }
        }
        .opacity(slot.kind == .number ? (project.textSettings.numberOpacity ?? 0.3) : 1.0)
        .frame(width: r.width, height: r.height)
        .rotationEffect(.degrees(slot.style.angle ?? 0))
        .offset(x: r.minX, y: r.minY)
    }

    @ViewBuilder
    private func content(_ r: CGRect) -> some View {
        switch slot.kind {
            case .homeLogo  : glowed(logo(project.homeTeam, r), r)
            case .awayLogo  : glowed(logo(project.awayTeam, r), r)
            case .homeScore : text("\(project.homeScore)", r)
            case .awayScore : text("\(project.awayScore)", r)
            case .title     : text(project.title, r)
            case .dateTime  : text(project.dateString, r)
            case .time      : text(project.timeString, r)
            case .homeName  : text(project.homeTeam?.name ?? "", r)
            case .awayName  : text(project.awayTeam?.name ?? "", r)
            case .text1, .text2, .text3, .text4, .text5: text(project.extraText(for: slot.kind), r)
            case .address   :
                if slot.style.twoLines == true, let rows = AddressWrap.split(project.address) {
                    let half = CGRect(x: 0, y: 0, width: r.width, height: r.height / 2)
                    AnyView(VStack(spacing: 0) {
                        text(rows.0, half).frame(width: half.width, height: half.height)
                        text(rows.1, half).frame(width: half.width, height: half.height)
                    })
                } else {
                    text(project.address, r)
                }
            case .versus    : text(project.versusText, r)
            case .separator : Rectangle().fill(Color(hex: slot.style.fillHex))
            case .sponsor   : glowed(sponsorImage(project.activeSponsor, r), r)
            case .sponsor2  : glowed(sponsorImage(project.activeSponsor2, r), r)
            default         : text(project.player.text(for: slot.kind), r)
        }
    }

    /// A logo or sponsor image, with a colored border that follows its shape (the transparent PNG edge): copies of the
    /// image, filled with the border color, are placed around it in a circle, and the image itself goes on top.
    @ViewBuilder
    private func borderedImage(_ image: UIImage, _ r: CGRect) -> some View {
        if let hex = slot.style.logoBorderHex {
            let radius: CGFloat = max(min(r.width, r.height) * 0.03 * CGFloat(slot.style.logoBorderWidth ?? 1.0), 0.5)
            let color: Color = Color(hex: hex)
            ZStack {
                ForEach(0..<32, id: \.self) { (index: Int) in
                    let angle: Double = Double(index) / 32.0 * 2.0 * Double.pi
                    Image(uiImage: image)
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(color)
                        .offset(x: CGFloat(cos(angle)) * radius, y: CGFloat(sin(angle)) * radius)
                }
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            }
        } else {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }

    @ViewBuilder
    private func sponsorImage(_ sponsor: SponsorRef?, _ r: CGRect) -> some View {
        if let sponsor, let image = LogoStore.shared.image(named: sponsor.fileName) {
            borderedImage(image, r)
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func logo(_ team: TeamRef?, _ r: CGRect) -> some View {
        if let team, let image = LogoStore.shared.image(named: team.logoFileName) {
            borderedImage(image, r)
        } else if let team, !team.name.isEmpty {
            // No logo: the name stands in its place
            let ts: TextStyleSettings = project.textSettings
            GeometryReader { (geo: GeometryProxy) in
                TeamNameLogo(name: team.name, fontName: project.fontName,
                             fill: Color(hex: ts.fillHex),
                             stroke: ts.outline ? Color(hex: ts.strokeHex) : nil,
                             size: geo.size)
            }
        } else {
            Color.clear
        }
    }

    /// The text of a slot, with its glow (a soft colored halo, e.g. a red glow around an orange score).
    private func text(_ original: String, _ r: CGRect) -> AnyView {
        let base: AnyView = plainText(original, r)
        guard let hex = slot.style.glowHex else { return base }
        let isScore: Bool = slot.kind.isScore && scoreFontSize != nil
        let fontSize: CGFloat = isScore ? scoreFontSize! : r.height * slot.style.fontScale
        let radius: CGFloat = fontSize * 0.07 * CGFloat(slot.style.glowSize ?? 1.0)
        let spread: CGFloat = CGFloat(min(max(slot.style.glowSpread ?? 1.0, 0.2), 2.0))
        let strength: Double = min(max(slot.style.glowOpacity ?? 0.6, 0.05), 1.0)
        let color: Color = Color(hex: hex)
        return AnyView(base
            .shadow(color: color.opacity(strength), radius: radius)
            .shadow(color: color.opacity(strength * 0.8), radius: radius * (1.0 + 1.2 * spread))
            .shadow(color: color.opacity(strength * 0.55), radius: radius * (1.0 + 3.0 * spread)))
    }

    /// A logo or sponsor with its glow: three soft shadows in the glow color, which follow the shape of the image.
    private func glowed<V: View>(_ view: V, _ r: CGRect) -> AnyView {
        guard let hex = slot.style.glowHex else { return AnyView(view) }
        let radius: CGFloat = min(r.width, r.height) * 0.05 * CGFloat(slot.style.glowSize ?? 1.0)
        let spread: CGFloat = CGFloat(min(max(slot.style.glowSpread ?? 1.0, 0.2), 2.0))
        let strength: Double = min(max(slot.style.glowOpacity ?? 0.6, 0.05), 1.0)
        let color: Color = Color(hex: hex)
        return AnyView(view
            .shadow(color: color.opacity(strength), radius: radius)
            .shadow(color: color.opacity(strength * 0.8), radius: radius * (1.0 + 1.2 * spread))
            .shadow(color: color.opacity(strength * 0.55), radius: radius * (1.0 + 3.0 * spread)))
    }

    private func plainText(_ original: String, _ r: CGRect) -> AnyView {
        let item: ItemStyle? = slot.style.item
        let string: String = item?.uppercase == true ? original.uppercased() : original
        let isScore  = slot.kind.isScore && scoreFontSize != nil
        var fontSize = isScore ? scoreFontSize! : r.height * slot.style.fontScale
        if (slot.kind == .homeName || slot.kind == .awayName), let shared = nameFontSize { fontSize = shared }
        if slot.kind.isStatValue, let shared = statValueSize { fontSize = shared }
        if slot.kind.isStatLabel, let shared = statLabelSize { fontSize = shared }
        if (slot.kind == .firstName || slot.kind == .lastName) && nameShrink < 1 { fontSize *= nameShrink }
        let wrapsHere: Bool = slot.style.wrap == true && (item?.canWrap ?? true)
        if let item, item.needsStyledRendering, !isScore, !wrapsHere {
            return AnyView(StyledText(text: string, fontName: project.fontName(for: slot.kind), fontSize: fontSize,
                                      fill: Color(hex: slot.style.fillHex),
                                      stroke: slot.style.strokeHex.map { Color(hex: $0) },
                                      strokeFraction: CGFloat(slot.style.strokeWidth),
                                      hollow: slot.style.hollow == true,
                                      item: item, size: r.size, alignment: TextAlign(slot.style.align),
                                      gradientAmount: slot.style.gradientAmount))
        }
        let wrapShadow: Bool = wrapsHere && item?.shadow == true
        let drawn: OutlinedText = OutlinedText(text        : string,
                            fontName    : project.fontName(for: slot.kind),
                            fontSize    : fontSize,
                            fill        : Color(hex: slot.style.fillHex),
                            stroke      : slot.style.strokeHex.map { Color(hex: $0) },
                            strokeWidth : fontSize * slot.style.strokeWidth,
                            size        : r.size,
                            shrinkToFit : !isScore,
                            tracking    : wrapsHere ? CGFloat(item?.tracking ?? 0) * fontSize : 0,
                            gradientAmount: slot.style.gradientAmount,
                            hollow      : slot.style.hollow == true,
                            alignment   : TextAlign(slot.style.align),
                            wrap        : slot.style.wrap == true)
        if wrapShadow {
            return AnyView(drawn.shadow(color: Color.black.opacity(0.55), radius: fontSize * 0.12, x: 0, y: fontSize * 0.06))
        }
        return AnyView(drawn)
    }
}


/// Colored gradient from the edge where the scores sit, like the built-in overlay's (same geometry and strength).
private struct ColorScrim: View {
    let hex: String
    let kind: TemplateKind
    let orientation: LayoutOrientation
    let dim: Double

    var body: some View {
        let color: Color = Color(hex: hex)
        if kind == .gameDay {
            LinearGradient(colors: [color.opacity(0.40 * dim), color.opacity(0.80 * dim)], startPoint: .top, endPoint: .bottom)
        } else {
            let points: (UnitPoint, UnitPoint) = ends
            LinearGradient(colors: [color.opacity(0.85 * dim), color.opacity(0)], startPoint: points.0, endPoint: points.1)
        }
    }

    private var ends: (UnitPoint, UnitPoint) {
        switch orientation {
            case .horizontal    : return (UnitPoint(x: 0.5, y: 1),    UnitPoint(x: 0.5, y: 0.45))
            case .horizontalTop : return (UnitPoint(x: 0.5, y: 0),    UnitPoint(x: 0.5, y: 0.55))
            case .verticalLeft  : return (UnitPoint(x: 0,   y: 0.5),  UnitPoint(x: 0.55, y: 0.5))
            case .verticalRight : return (UnitPoint(x: 1,   y: 0.5),  UnitPoint(x: 0.45, y: 0.5))
        }
    }
}
