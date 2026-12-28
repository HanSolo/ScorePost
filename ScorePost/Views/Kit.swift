//
//  Kit.swift
//  ScorePost
//
//  The few building blocks every panel uses, so the whole app is operated the same way:
//  a slider row with a reset button, a collapsible section that remembers whether it is open,
//  and an info button that shows a hint in a popover instead of a block of small text.
//

import SwiftUI


/// Slider row: label, slider, value in percent and a reset button (it fades when the value is the default).
/// A double tap on the row resets too.
struct ParamSlider: View {
    let title : String
    @Binding var value : Double
    let range : ClosedRange<Double>
    var reset : Double = 1.0

    @FocusState private var typing: Bool

    /// The value as a whole percent; typing a number sets it (kept inside the range of the slider).
    private var percent: Binding<Int> {
        Binding<Int>(
            get: { Int((value * 100).rounded()) },
            set: { (newValue: Int) in
                let typed: Double = Double(newValue) / 100.0
                value = min(max(typed, range.lowerBound), range.upperBound)
            })
    }

    var body: some View {
        let isDefault: Bool = abs(value - reset) <= 0.0001
        HStack(spacing: 8) {
            Text(title)
                .frame(width: 90, alignment: .leading)
                .resetOnDoubleTap($value, to: reset)
            Slider(value: $value, in: range)
                .resetOnDoubleTap($value, to: reset)
            // The number can be typed: tap it, enter the percent, tap the check mark.
            HStack(spacing: 2) {
                TextField("", value: percent, format: .number)
                    .keyboardType(.numberPad)
                    .multilineTextAlignment(.trailing)
                    .font(.caption.monospacedDigit())
                    .frame(width: 36)
                    .focused($typing)
                    .selectAllOnEdit()
                    .accessibilityLabel("\(title) in percent")
                Text("%").font(.caption).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 3)
            .background(Color.secondary.opacity(typing ? 0.3 : 0.12), in: RoundedRectangle(cornerRadius: 6))
            if typing {
                Button { typing = false } label: {
                    Image(systemName: "checkmark.circle.fill").font(.body)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Done")
            } else {
                Button {
                    value = reset
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                } label: {
                    Image(systemName: "arrow.counterclockwise").font(.caption)
                }
                .buttonStyle(.borderless)
                .opacity(isDefault ? 0.25 : 1.0)
                .disabled(isDefault)
                .accessibilityLabel("Reset \(title)")
            }
        }
    }
}


/// A hint behind a small button: a popover instead of a block of text in the panel.
struct InfoNote: View {
    let text: String
    @State private var shown: Bool = false

    var body: some View {
        HStack {
            Button { shown = true } label: {
                Label("Tip", systemImage: "info.circle").font(.caption)
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .popover(isPresented: $shown) {
                Text(text)
                    .font(.callout)
                    .padding()
                    .frame(maxWidth: 320, alignment: .leading)
                    .presentationCompactAdaptation(.popover)
            }
            Spacer(minLength: 0)
        }
    }
}


/// A titled group of controls that can be folded. Whether it is open is remembered per `key`.
struct KitSection<Content: View>: View {
    let title : String
    @AppStorage private var open: Bool
    let content: Content

    init(_ title: String, key: String, open defaultOpen: Bool = true, @ViewBuilder content: () -> Content) {
        self.title = title
        self._open = AppStorage(wrappedValue: defaultOpen, "ScorePost.section.\(key)")
        self.content = content()
    }

    var body: some View {
        DisclosureGroup(isExpanded: $open) {
            VStack(alignment: .leading, spacing: 10) { content }
                .padding(.top, 8)
        } label: {
            Text(title).font(.headline)
        }
    }
}


/// A row with a label on the left and a control on the right (a switch, a color, a menu).
struct KitRow<Trailing: View>: View {
    let title: String
    let trailing: Trailing

    init(_ title: String, @ViewBuilder trailing: () -> Trailing) {
        self.title = title
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
            Spacer(minLength: 8)
            trailing
        }
    }
}


/// Selects the whole content of a number field when editing starts, so the first digit replaces the old number.
/// SwiftUI has no "select all", so this listens for the UIKit notification and only acts on number pad fields.
struct SelectAllOnEdit: ViewModifier {
    func body(content: Content) -> some View {
        content.onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { (note: Notification) in
            guard let field: UITextField = note.object as? UITextField, field.keyboardType == .numberPad else { return }
            DispatchQueue.main.async { field.selectAll(nil) }
        }
    }
}

extension View {
    func selectAllOnEdit() -> some View { modifier(SelectAllOnEdit()) }
}
