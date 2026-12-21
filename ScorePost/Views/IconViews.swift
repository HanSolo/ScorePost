//
//  IconViews.swift
//  ScorePost
//
//  Icons for the Game Day texts: the sheet to choose one (SF Symbols by sport, or an own icon), a row for the
//  Library, the editor to rename one, and the import shared by the sheet and the Library.
//

import SwiftUI
import SwiftData
import PhotosUI
import UniformTypeIdentifiers


/// Adds own icons: transparent padding is trimmed, the aspect ratio is kept.
enum IconImporter {
    /// Returns how many of the files could not be imported.
    @MainActor
    static func add(_ items: [(String, Data)], context: ModelContext) async -> Int {
        var failed: Int = 0
        for (name, data) in items {
            let png: Data? = await Task.detached(priority: .userInitiated) { () -> Data? in
                LogoProcessor.trimmedPNG(from: data, maxSide: 512)
            }.value
            let icon: IconItem = IconItem(name: name)
            if let png, (try? LogoStore.shared.save(pngData: png, as: icon.fileName)) != nil {
                context.insert(icon)
            } else {
                failed += 1
            }
        }
        try? context.save()
        return failed
    }

    static func prettyName(_ raw: String) -> String {
        raw.replacingOccurrences(of: "_", with: " ")
           .replacingOccurrences(of: "-", with: " ")
           .trimmingCharacters(in: .whitespaces)
    }

    @MainActor
    static func delete(_ icon: IconItem, context: ModelContext) {
        LogoStore.shared.delete(icon.fileName)
        context.delete(icon)
    }
}


struct IconRow: View {
    let name     : String
    let fileName : String

    init(icon: IconItem) {
        self.name     = icon.name
        self.fileName = icon.fileName
    }

    var body: some View {
        HStack(spacing: 12) {
            if let image = LogoStore.shared.image(named: fileName) {
                Image(uiImage: image.withRenderingMode(.alwaysTemplate))
                    .resizable().scaledToFit()
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.primary)
            } else {
                Image(systemName: "questionmark.square").frame(width: 44, height: 44)
            }
            Text(name).lineLimit(1)
        }
    }
}


struct IconEditView: View {
    @Bindable var icon: IconItem

    var body: some View {
        Form {
            Section {
                if let image = LogoStore.shared.image(named: icon.fileName) {
                    Image(uiImage: image).resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 140)
                        .padding()
                        .background(Color.gray.opacity(0.35))
                }
            }
            Section("Details") {
                TextField("Icon name", text: $icon.name)
                    .autocorrectionDisabled()
            }
        }
        .navigationTitle(icon.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}


/// Choose the icon of one text: none, an SF Symbol from the sports list, or an own icon.
struct IconPickerSheet: View {
    /// The current value of `ItemStyle.icon` (SF Symbol name, "icon:<id>" or empty).
    let current          : String
    /// Own icons keep their colors instead of taking the text color.
    let keepsColors      : Bool
    let onPick           : (String) -> Void
    let onKeepsColors    : (Bool) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \IconItem.name) private var icons: [IconItem]

    @State private var photoItems   : [PhotosPickerItem] = []
    @State private var showPhotos   : Bool = false
    @State private var showFiles    : Bool = false
    @State private var busy         : Bool = false
    @State private var message      : String?

    private let columns: [GridItem] = [GridItem(.adaptive(minimum: 58), spacing: 8)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Button {
                        onPick(""); dismiss()
                    } label: {
                        HStack {
                            Label("No icon", systemImage: "nosign")
                            Spacer()
                            if current.isEmpty { Image(systemName: "checkmark") }
                        }
                    }
                    .buttonStyle(.plain)

                    ForEach(IconCatalog.groups) { (group: IconCatalog.Group) in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.title).font(.headline)
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(group.symbols, id: \.self) { (symbol: String) in
                                    symbolCell(symbol)
                                }
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("My icons").font(.headline)
                        if icons.isEmpty {
                            Text("Import a PNG with a transparent background. It takes the color of the text unless you keep its own colors.")
                                .font(.caption).foregroundStyle(.secondary)
                        } else {
                            LazyVGrid(columns: columns, spacing: 8) {
                                ForEach(icons) { (icon: IconItem) in ownCell(icon) }
                            }
                            Toggle("Keep the colors of my icons", isOn: Binding(get: { keepsColors }, set: { (on: Bool) in onKeepsColors(on) }))
                                .font(.callout)
                        }
                        Menu {
                            Button("From Photos", systemImage: "photo") { showPhotos = true }
                            Button("From Files", systemImage: "folder") { showFiles = true }
                        } label: {
                            Label("Import icon...", systemImage: "plus.square.on.square")
                        }
                    }
                }
                .padding()
            }
            .overlay {
                if busy {
                    ProgressView("Importing...")
                        .padding()
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .navigationTitle("Icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .photosPicker(isPresented: $showPhotos, selection: $photoItems, matching: .images)
            .onChange(of: photoItems) { _, items in
                guard !items.isEmpty else { return }
                Task { await importPhotos(items) }
            }
            .fileImporter(isPresented: $showFiles, allowedContentTypes: [.image], allowsMultipleSelection: true) { result in
                guard case .success(let urls) = result else { return }
                Task { await importFiles(urls) }
            }
            .alert("ScorePost", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(message ?? "")
            }
        }
    }

    private func symbolCell(_ symbol: String) -> some View {
        Button { onPick(symbol); dismiss() } label: {
            Image(systemName: symbol)
                .font(.title2)
                .frame(width: 54, height: 54)
                .foregroundStyle(current == symbol ? Color.white : Color.primary)
                .background(current == symbol ? Color.accentColor : Color.secondary.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func ownCell(_ icon: IconItem) -> some View {
        let reference: String = IconItem.reference(for: icon.id)
        return Button { onPick(reference); dismiss() } label: {
            Group {
                if let image = LogoStore.shared.image(named: icon.fileName) {
                    Image(uiImage: image.withRenderingMode(.alwaysTemplate)).resizable().scaledToFit()
                } else {
                    Image(systemName: "questionmark")
                }
            }
            .padding(8)
            .frame(width: 54, height: 54)
            .foregroundStyle(current == reference ? Color.white : Color.primary)
            .background(current == reference ? Color.accentColor : Color.secondary.opacity(0.15),
                        in: RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private func importPhotos(_ items: [PhotosPickerItem]) async {
        busy = true
        defer { busy = false; photoItems = [] }
        var named: [(String, Data)] = []
        var unread: Int = 0
        for (index, item) in items.enumerated() {
            guard let data = try? await item.loadTransferable(type: Data.self) else { unread += 1; continue }
            named.append(("Icon \(icons.count + index + 1)", data))
        }
        let failed: Int = await IconImporter.add(named, context: context) + unread
        if failed > 0 { message = "\(failed) file(s) could not be imported." }
    }

    private func importFiles(_ urls: [URL]) async {
        busy = true
        defer { busy = false }
        var named: [(String, Data)] = []
        var unread: Int = 0
        for url in urls {
            let scoped: Bool = url.startAccessingSecurityScopedResource()
            let data: Data? = try? Data(contentsOf: url)
            if scoped { url.stopAccessingSecurityScopedResource() }
            if let data {
                named.append((IconImporter.prettyName(url.deletingPathExtension().lastPathComponent), data))
            } else {
                unread += 1
            }
        }
        let failed: Int = await IconImporter.add(named, context: context) + unread
        if failed > 0 { message = "\(failed) file(s) could not be imported." }
    }
}
