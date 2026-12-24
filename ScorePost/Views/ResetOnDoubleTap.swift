//
//  ResetOnDoubleTap.swift
//  ScorePost
//
//  A double tap on a slider row (the label, the slider or the value) puts the value back to its default,
//  like in Lightroom.
//

import SwiftUI
import UIKit


struct ResetOnDoubleTap: ViewModifier {
    @Binding var value : Double
    let defaultValue   : Double

    func body(content: Content) -> some View {
        content.simultaneousGesture(
            TapGesture(count: 2).onEnded {
                guard abs(value - defaultValue) > 0.0001 else { return }
                value = defaultValue
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
        )
    }
}


extension View {
    /// Double tap resets the value to `defaultValue`.
    func resetOnDoubleTap(_ value: Binding<Double>, to defaultValue: Double) -> some View {
        modifier(ResetOnDoubleTap(value: value, defaultValue: defaultValue))
    }
}
