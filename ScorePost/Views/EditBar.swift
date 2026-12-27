//
//  EditBar.swift
//  ScorePost
//
//  The small bar under the preview in Design mode: undo, redo and "hold to compare" (shows the photo without the
//  overlay and texts while the finger stays on the button). Also the settings sheet behind the gear button.
//

import SwiftUI


struct EditBar: View {
    @Bindable var project : EditorProject

    var body: some View {
        HStack(spacing: 18) {
            Button { project.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
            }
            .disabled(!project.canUndo)
            .accessibilityLabel("Undo")

            Button { project.redo() } label: {
                Image(systemName: "arrow.uturn.forward")
            }
            .disabled(!project.canRedo)
            .accessibilityLabel("Redo")

            Spacer()

            // A touch-and-hold button: a plain Button cannot report "finger still down".
            Label(project.showOriginal ? "Original" : "Hold to compare", systemImage: "eye")
                .font(.footnote)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Capsule().fill(project.showOriginal ? Color.accentColor.opacity(0.3) : Color.secondary.opacity(0.15)))
                .contentShape(Capsule())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { (_: DragGesture.Value) in if !project.showOriginal { project.showOriginal = true } }
                    .onEnded { (_: DragGesture.Value) in project.showOriginal = false })
                .accessibilityLabel("Hold to compare with the original photo")
        }
        .font(.body)
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
        .onDisappear { project.showOriginal = false }
    }
}


/// Settings that are not about one post: safe zone and the file format of the export.
struct SettingsSheet: View {
    @Binding var showSafeZone : Bool
    @Binding var exportAsJPEG : Bool
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Preview") {
                    Toggle("Show safe zone", isOn: $showSafeZone)
                    Text("The safe zone dims the area that social networks may cover. Items snap to its red lines.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Export") {
                    Toggle("Export as JPEG (otherwise PNG)", isOn: $exportAsJPEG)
                    Text("The image is saved to your photo library with the Save button.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium])
    }
}
