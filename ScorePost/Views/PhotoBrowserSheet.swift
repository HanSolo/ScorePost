//
//  PhotoBrowserSheet.swift
//  ScorePost
//
//  Pick a background photo from the Files app: a remembered camera folder shown as a grid (newest first, with
//  the in-camera star rating and a filter), or a single file. RAW files are supported.
//

import SwiftUI
import UniformTypeIdentifiers


nonisolated struct BrowserItem: Identifiable, Hashable, Sendable {
    var url         : URL
    var isRaw       : Bool
    var modified    : Date
    var captureDate : Date?
    var rating      : Int?

    var id: URL { url }
    var sortDate: Date { captureDate ?? modified }
    /// RAW and JPEG of one shot share this.
    var pairKey: String { url.deletingPathExtension().path.lowercased() }
}


@MainActor @Observable
final class PhotoBrowserModel {
    var folder    : URL?
    var items     : [BrowserItem] = []
    var loading   : Bool = false
    var reading   : Bool = false
    private var generation: Int = 0
    private var indexByURL: [URL: Int] = [:]

    func load(folder: URL) {
        self.folder = folder
        items = []
        loading = true
        reading = false
        generation += 1
        let gen: Int = generation
        Task {
            let found: [BrowserItem] = await Task.detached(priority: .userInitiated) {
                PhotoBrowserModel.scan(folder)
            }.value
            guard gen == generation else { return }
            items = found
            loading = false
            readDetails(gen)
        }
    }

    func clear() {
        generation += 1
        folder = nil
        items = []
        loading = false
        reading = false
    }

    nonisolated private static func scan(_ folder: URL) -> [BrowserItem] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        guard let enumerator = FileManager.default.enumerator(at: folder,
                                                              includingPropertiesForKeys: keys,
                                                              options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { return [] }
        var result: [BrowserItem] = []
        for case let url as URL in enumerator {
            if result.count >= 3000 { break }
            guard PhotoFiles.isSupported(url) else { continue }
            let values: URLResourceValues? = try? url.resourceValues(forKeys: Set(keys))
            guard values?.isRegularFile == true else { continue }
            let item = BrowserItem(url: url,
                                   isRaw: PhotoFiles.isRaw(url),
                                   modified: values?.contentModificationDate ?? Date.distantPast,
                                   captureDate: nil,
                                   rating: nil)
            result.append(item)
        }
        result.sort { (a: BrowserItem, b: BrowserItem) -> Bool in a.sortDate > b.sortDate }
        return result
    }

    /// Capture time and star rating of every file, in the background (a card reader is slow).
    private func readDetails(_ gen: Int) {
        let urls: [URL] = items.map { (item: BrowserItem) -> URL in item.url }
        var index: [URL: Int] = [:]
        for (position, url) in urls.enumerated() { index[url] = position }
        indexByURL = index
        if urls.isEmpty { return }
        reading = true
        Task.detached(priority: .utility) { [weak self] in
            var batch: [PhotoInfo] = []
            for (position, url) in urls.enumerated() {
                if Task.isCancelled { return }
                batch.append(PhotoFiles.info(url: url))
                let last: Bool = position == urls.count - 1
                if batch.count >= 25 || last {
                    let chunk: [PhotoInfo] = batch
                    batch = []
                    await self?.apply(chunk, gen: gen, last: last)
                }
            }
        }
    }

    private func apply(_ infos: [PhotoInfo], gen: Int, last: Bool) {
        guard gen == generation else { return }
        for info in infos {
            guard let position = indexByURL[info.url], position < items.count, items[position].url == info.url else { continue }
            items[position].captureDate = info.captureDate
            items[position].rating      = info.rating
        }
        if last {
            items.sort { (a: BrowserItem, b: BrowserItem) -> Bool in a.sortDate > b.sortDate }
            var index: [URL: Int] = [:]
            for (position, item) in items.enumerated() { index[item.url] = position }
            indexByURL = index
            reading = false
        }
    }
}


struct PhotoBrowserSheet: View {
    let onPick: (URL) -> Void

    private enum ImportKind { case folder, file }

    @Environment(\.dismiss) private var dismiss
    @State private var model          = PhotoBrowserModel()
    @State private var importKind     : ImportKind = .folder
    @State private var showImporter   = false
    @State private var errorText      : String?
    @AppStorage("browserHideJPEGCopies") private var hideJPEGCopies = true
    /// 0 = all photos, 1 = only rated photos, 2...5 = at least that many stars. Remembered.
    @AppStorage("browserMinStars") private var minStars: Int = 0

    /// Width of a thumbnail in points (remembered). Large thumbnails are decoded at a higher resolution.
    @AppStorage("browserThumbSize") private var thumbSize: Double = 120

    private var columns: [GridItem] { [GridItem(.adaptive(minimum: CGFloat(thumbSize)), spacing: 6)] }
    private var thumbPixels: CGFloat { thumbSize > 170 ? 1000 : 500 }

    private var visibleItems: [BrowserItem] {
        var list: [BrowserItem] = model.items
        if hideJPEGCopies {
            var rawKeys: Set<String> = []
            for item in list where item.isRaw { rawKeys.insert(item.pairKey) }
            list = list.filter { (item: BrowserItem) -> Bool in item.isRaw || !rawKeys.contains(item.pairKey) }
        }
        if minStars > 0 {
            list = list.filter { (item: BrowserItem) -> Bool in (item.rating ?? 0) >= minStars }
        }
        return list
    }

    /// All files are read and none has a star rating: probably the camera does not store it in the file.
    private var noRatingsFound: Bool {
        if model.loading || model.reading || model.items.isEmpty { return false }
        for item in model.items where (item.rating ?? 0) > 0 { return false }
        return true
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle(model.folder?.lastPathComponent ?? "Photos from Files")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Choose folder…", systemImage: "folder") { request(.folder) }
                            Button("Choose single file…", systemImage: "doc") { request(.file) }
                            Toggle("Hide JPEG copies of RAW files", isOn: $hideJPEGCopies)
                            if let folder = model.folder {
                                Button("Reload", systemImage: "arrow.clockwise") { model.load(folder: folder) }
                                Button("Forget folder", systemImage: "xmark.circle", role: .destructive) {
                                    FolderAccess.shared.forget()
                                    model.clear()
                                }
                            }
                        } label: {
                            Label("Options", systemImage: "ellipsis.circle")
                        }
                    }
                }
                .fileImporter(isPresented: $showImporter,
                              allowedContentTypes: importKind == .folder ? [UTType.folder] : [UTType.image, UTType.rawImage]) { result in
                    handle(result)
                }
                .alert("ScorePost", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
                    Button("OK", role: .cancel) {}
                } message: {
                    Text(errorText ?? "")
                }
        }
        .onAppear {
            if model.folder == nil, let url = FolderAccess.shared.restore() { model.load(folder: url) }
        }
    }

    @ViewBuilder private var content: some View {
        if model.folder == nil {
            VStack(spacing: 16) {
                ContentUnavailableView("Choose a folder",
                                       systemImage: "folder",
                                       description: Text("Pick the folder with the photos you copied from your camera (JPEG or RAW). ScorePost remembers it, so next time the photos are one tap away."))
                Button("Choose folder…", systemImage: "folder") { request(.folder) }
                    .buttonStyle(.borderedProminent)
                Button("Choose single file…", systemImage: "doc") { request(.file) }
            }
            .padding()
        } else {
            VStack(spacing: 0) {
                header
                if noRatingsFound {
                    Label("No star ratings found in this folder. Not every camera stores its rating inside the file.",
                          systemImage: "info.circle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
                if model.loading {
                    ProgressView("Reading folder…").frame(maxHeight: .infinity)
                } else if visibleItems.isEmpty {
                    ContentUnavailableView(minStars > 0 ? "No photos with this rating" : "No photos found",
                                           systemImage: "photo.on.rectangle",
                                           description: Text(minStars > 0 ? "Change the filter, or wait until all ratings are read." : "This folder has no photos ScorePost can open."))
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 6) {
                            ForEach(visibleItems) { item in
                                Button {
                                    onPick(item.url)
                                    dismiss()
                                } label: {
                                    BrowserCell(item: item, pixels: thumbPixels)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(6)
                    }
                }
            }
        }
    }

    private var header: some View {
        VStack(spacing: 2) {
            HStack(spacing: 10) {
                Picker("Stars", selection: $minStars) {
                    Text("All photos").tag(0)
                    Text("Only rated photos").tag(1)
                    ForEach(2..<6, id: \.self) { (stars: Int) in
                        Text("\(stars) ★ and more").tag(stars)
                    }
                }
                .pickerStyle(.menu)
                Spacer()
                if model.reading { ProgressView().controlSize(.small) }
                Text("\(visibleItems.count) photos")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Image(systemName: "photo").font(.caption2).foregroundStyle(.secondary)
                Slider(value: $thumbSize, in: 80...380)
                Image(systemName: "photo").font(.title3).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 4)
    }

    private func request(_ kind: ImportKind) {
        importKind = kind
        showImporter = true
    }

    private func handle(_ result: Result<URL, Error>) {
        switch result {
            case .failure(let error):
                errorText = error.localizedDescription
            case .success(let url):
                if importKind == .folder {
                    FolderAccess.shared.choose(url)
                    model.load(folder: url)
                } else {
                    onPick(url)
                    dismiss()
                }
        }
    }
}


private struct BrowserCell: View {
    let item: BrowserItem
    let pixels: CGFloat
    @State private var image: UIImage?

    var body: some View {
        // 3:2 like most camera photos; the whole photo is shown (portrait shots are not cropped)
        Color.black.opacity(0.85)
            .aspectRatio(3.0 / 2.0, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                } else {
                    ZStack { Rectangle().fill(.quaternary); ProgressView() }
                }
            }
            .clipped()
            .overlay(alignment: .bottomLeading) {
                if let rating = item.rating, rating > 0 {
                    HStack(spacing: 2) {
                        Image(systemName: "star.fill")
                        Text("\(rating)")
                    }
                    .font(.caption2.bold())
                    .foregroundStyle(.yellow)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: Capsule())
                    .padding(4)
                }
            }
            .overlay(alignment: .topTrailing) {
                if item.isRaw {
                    Text(item.url.pathExtension.uppercased())
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 4).padding(.vertical, 2)
                        .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
                        .padding(4)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                Text(item.sortDate.formatted(date: .omitted, time: .standard))
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 4).padding(.vertical, 2)
                    .background(.black.opacity(0.6), in: RoundedRectangle(cornerRadius: 4))
                    .padding(4)
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
            .task(id: "\(item.url.path)|\(Int(pixels))") {
                image = await ThumbnailCache.shared.image(for: item.url, maxPixel: pixels)
            }
    }
}
