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

            if let variant = project.variant {
                if let mask = MaskProvider.image(for: project.template, variant: variant) {
                    Image(uiImage: mask)
                        .resizable()
                        .frame(width: size.width, height: size.height)
                }

                let scoreFontSize = sharedScoreFontSize(for: variant, canvas: size)
                ForEach(variant.slots) { slot in
                    SlotView(slot: slot, project: project, canvas: size, scoreFontSize: scoreFontSize)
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
                                                             width          : r.width,
                                                             strokeFraction : slot.style.strokeWidth))
            }
        }
        return best
    }

    @ViewBuilder
    private var background: some View {
        if let photo = project.photo, let frame = project.photoFrame {
            Image(uiImage: photo)
                .resizable()
                .frame(width: frame.width, height: frame.height)
                .offset(x: frame.minX, y: frame.minY)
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

    var body: some View {
        let r = slot.rect.rect(in: canvas)
        content(r)
            .frame(width: r.width, height: r.height)
            .offset(x: r.minX, y: r.minY)
    }

    @ViewBuilder
    private func content(_ r: CGRect) -> some View {
        switch slot.kind {
            case .homeLogo  : logo(project.homeTeam)
            case .awayLogo  : logo(project.awayTeam)
            case .homeScore : text("\(project.homeScore)", r)
            case .awayScore : text("\(project.awayScore)", r)
            case .title     : text(project.title, r)
            case .dateTime  : text(PostDateFormat.date.string(from: project.date), r)
            case .time      : text(PostDateFormat.time.string(from: project.date), r)
            case .address   : text(project.address, r)
            case .versus    : text("vs", r)
            case .separator : Rectangle().fill(Color(hex: slot.style.fillHex))
        }
    }

    @ViewBuilder
    private func logo(_ team: TeamRef?) -> some View {
        if let team, let image = LogoStore.shared.image(named: team.logoFileName) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        } else {
            Color.clear
        }
    }

    private func text(_ string: String, _ r: CGRect) -> some View {
        let isScore  = slot.kind.isScore && scoreFontSize != nil
        let fontSize = isScore ? scoreFontSize! : r.height * slot.style.fontScale
        return OutlinedText(text        : string,
                            fontName    : slot.kind.isScore ? project.scoreFontName : project.fontName,
                            fontSize    : fontSize,
                            fill        : Color(hex: slot.style.fillHex),
                            stroke      : slot.style.strokeHex.map { Color(hex: $0) },
                            strokeWidth : fontSize * slot.style.strokeWidth,
                            size        : r.size,
                            shrinkToFit : !isScore)
    }
}
