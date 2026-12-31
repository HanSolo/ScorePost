//
//  EditBar.swift
//  ScorePost
//
//  The small bar left of the panel grip in Design mode: undo, redo and "hold to compare"
//  (shows the photo without the overlay and texts while the finger stays on the button). Also the settings sheet behind the gear button.
//

import SwiftUI


struct EditBar: View {
    @Bindable var project : EditorProject
    /// Width and height of each button.
    var size: CGFloat = 34

    var body: some View {
        HStack(spacing: 2) {
            Button { project.undo() } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(width: size, height: size)
            }
            .disabled(!project.canUndo)
            .accessibilityLabel("Undo")

            Button { project.redo() } label: {
                Image(systemName: "arrow.uturn.forward")
                    .frame(width: size, height: size)
            }
            .disabled(!project.canRedo)
            .accessibilityLabel("Redo")

            // A touch-and-hold button: a plain Button cannot report "finger still down".
            Image(systemName: project.showOriginal ? "eye.fill" : "eye")
                .frame(width: size, height: size)
                .background(Circle().fill(project.showOriginal ? Color.accentColor.opacity(0.35) : Color.clear))
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { (_: DragGesture.Value) in if !project.showOriginal { project.showOriginal = true } }
                    .onEnded { (_: DragGesture.Value) in project.showOriginal = false })
                .accessibilityLabel("Hold to compare with the original photo")
        }
        .font(.body)
        .padding(.horizontal, 6)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.secondary.opacity(0.25), lineWidth: 0.5))
        .onDisappear { project.showOriginal = false }
    }
}


/// Settings that are not about one post: safe zone and the file format of the export.
struct SettingsSheet: View {
    @Binding var showSafeZone : Bool
    @Binding var exportAsJPEG : Bool
    /// Opens the Library (teams, logos, sponsors, overlays, fonts, export and import).
    var openLibrary: () -> Void = {}
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Library") {
                    Button {
                        dismiss()
                        openLibrary()
                    } label: {
                        Label("Teams, logos, sponsors, overlays and fonts", systemImage: "books.vertical")
                    }
                    Text("Import team logos, sponsor logos, overlays, icons and fonts, and move a setup to another device.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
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
        .presentationDetents([.medium, .large])
    }
}
