//
//  SessionPhotoStore.swift
//  ScorePost
//
//  Keeps the halftime and final background photos (and their zoom/pan) on disk. iOS ends an app in
//  the background after a while; without this the photos would be gone when it is opened again.
//  Files: Application Support/SessionPhotos/<league id>/<halftime|final>.jpg and .json
//  (The game day photo is kept per team by GameDayPhotoStore.)
//

import UIKit


final class SessionPhotoStore: @unchecked Sendable {
    static let shared = SessionPhotoStore()

    /// Folder of the active league. Resolved on the calling thread, never inside the background queue.
    private var directory: URL { AppDirectories.subdirectory(LeagueScope.folder("SessionPhotos")) }
    /// Serial queue: writes happen in the background but stay in order, and loads see them.
    private let queue     = DispatchQueue(label: "eu.hansolo.ScorePost.SessionPhotoStore", qos: .utility)

    private func imageURL(_ kind: TemplateKind)     -> URL { directory.appendingPathComponent("\(kind.rawValue).jpg") }
    private func transformURL(_ kind: TemplateKind) -> URL { directory.appendingPathComponent("\(kind.rawValue).json") }

    func save(image: UIImage, transform: PhotoTransform, kind: TemplateKind) {
        let imageFile     = imageURL(kind)
        let transformFile = transformURL(kind)
        queue.async {
            if let data = image.jpegData(compressionQuality: 0.92) {
                try? data.write(to: imageFile, options: .atomic)
            }
            Self.writeTransform(transform, to: transformFile)
        }
    }

    func save(transform: PhotoTransform, kind: TemplateKind) {
        let transformFile = transformURL(kind)
        queue.async { Self.writeTransform(transform, to: transformFile) }
    }

    func load(kind: TemplateKind) -> (image: UIImage, transform: PhotoTransform)? {
        let imageFile     = imageURL(kind)
        let transformFile = transformURL(kind)
        return queue.sync {
            guard let image = UIImage(contentsOfFile: imageFile.path) else { return nil }
            var transform = PhotoTransform()
            if let data = try? Data(contentsOf: transformFile),
               let decoded = try? JSONDecoder().decode(PhotoTransform.self, from: data) {
                transform = decoded
            }
            return (image, transform)
        }
    }

    func delete(kind: TemplateKind) {
        let imageFile     = imageURL(kind)
        let transformFile = transformURL(kind)
        queue.async {
            try? FileManager.default.removeItem(at: imageFile)
            try? FileManager.default.removeItem(at: transformFile)
        }
    }

    private nonisolated static func writeTransform(_ transform: PhotoTransform, to url: URL) {
        if let data = try? JSONEncoder().encode(transform) {
            try? data.write(to: url, options: .atomic)
        }
    }
}
