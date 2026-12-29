//
//  ExportRenderer.swift
//  ScorePost
//

import SwiftUI


@MainActor
enum ExportRenderer {
    /// Renders the project at the exact pixel size of its format (scale 1 = 1080 px wide).
    /// Use scale 2 for a 2160 px wide export.
    static func render(_ project: EditorProject, scale: CGFloat = 1) -> UIImage? {
        project.ensureDenoised()
        let size     = project.format.size
        let renderer = ImageRenderer(content: CanvasView(project: project)
                                                .frame(width: size.width, height: size.height))
        renderer.scale        = scale
        renderer.proposedSize = ProposedViewSize(size)
        return renderer.uiImage
    }
}
