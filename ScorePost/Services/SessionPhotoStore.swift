//
//  SessionPhotoStore.swift
//  ScorePost
//
//  Keeps the halftime and final background photos (and their zoom/pan) on disk. iOS ends an app in
//  the background after a while; without this the photos would be gone when it is opened again.
//  Files: Application Support/SessionPhotos/<halftime|final>.jpg and .json
//  (The game day photo is kept per team by GameDayPhotoStore.)
//

import UIKit


final class SessionPhotoStore: @unchecked Sendable {
    static let shared = SessionPhotoStore()

    private let directory = AppDirectories.subdirectory("SessionPhotos")
    /// Serial queue: writes happen in the background but stay in order, and loads see them.
    private let queue     = DispatchQueue(label: "eu.hansolo.ScorePost.SessionPhotoStore", qos: .utility)

    private func imageURL(_ kind: TemplateKind)     -> URL { directory.appendingPathComponent("\(kind.rawValue).jpg") }
    private func transformURL(_ kind: TemplateKind) -> URL { directory.appendingPathComponent("\(kind.rawValue).json") }

    func save(image: UIImage, transform: PhotoTransform, kind: TemplateKind) {
        queue.async {
            if let data = image.jpegData(compressionQuality: 0.92) {
                try? data.write(to: self.imageURL(kind), options: .atomic)
            }
            self.writeTransform(transform, kind: kind)
        }
    }

    func save(transform: PhotoTransform, kind: TemplateKind) {
        queue.async { self.writeTransform(transform, kind: kind) }
    }

    func load(kind: TemplateKind) -> (image: UIImage, transform: PhotoTransform)? {
        queue.sync {
            guard let image = UIImage(contentsOfFile: imageURL(kind).path) else { return nil }
            var transform = PhotoTransform()
            if let data = try? Data(contentsOf: transformURL(kind)),
               let decoded = try? JSONDecoder().decode(PhotoTransform.self, from: data) {
                transform = decoded
            }
            return (image, transform)
        }
    }

    func delete(kind: TemplateKind) {
        queue.async {
            try? FileManager.default.removeItem(at: self.imageURL(kind))
            try? FileManager.default.removeItem(at: self.transformURL(kind))
        }
    }

    private func writeTransform(_ transform: PhotoTransform, kind: TemplateKind) {
        if let data = try? JSONEncoder().encode(transform) {
            try? data.write(to: transformURL(kind), options: .atomic)
        }
    }
}
