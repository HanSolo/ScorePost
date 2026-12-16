//
//  GameDayPhotoStore.swift
//  ScorePost
//
//  Remembers the game day background photo (and its zoom/pan) per team, so it only has
//  to be chosen once. Files: Application Support/GameDayPhotos/<team id>.jpg and .json
//

import UIKit


final class GameDayPhotoStore: @unchecked Sendable {
    static let shared = GameDayPhotoStore()

    private let directory = AppDirectories.subdirectory("GameDayPhotos")
    /// Serial queue: writes happen in the background but stay in order, and loads see them.
    private let queue     = DispatchQueue(label: "eu.hansolo.ScorePost.GameDayPhotoStore", qos: .utility)

    private func imageURL(_ id: UUID)     -> URL { directory.appendingPathComponent("\(id.uuidString).jpg") }
    private func transformURL(_ id: UUID) -> URL { directory.appendingPathComponent("\(id.uuidString).json") }

    func save(image: UIImage, transform: PhotoTransform, for teamID: UUID) {
        queue.async {
            if let data = image.jpegData(compressionQuality: 0.92) {
                try? data.write(to: self.imageURL(teamID), options: .atomic)
            }
            self.writeTransform(transform, for: teamID)
        }
    }

    func save(transform: PhotoTransform, for teamID: UUID) {
        queue.async { self.writeTransform(transform, for: teamID) }
    }

    func load(for teamID: UUID) -> (image: UIImage, transform: PhotoTransform)? {
        queue.sync {
            guard let image = UIImage(contentsOfFile: imageURL(teamID).path) else { return nil }
            var transform = PhotoTransform()
            if let data = try? Data(contentsOf: transformURL(teamID)),
               let decoded = try? JSONDecoder().decode(PhotoTransform.self, from: data) {
                transform = decoded
            }
            return (image, transform)
        }
    }

    func delete(for teamID: UUID) {
        queue.async {
            try? FileManager.default.removeItem(at: self.imageURL(teamID))
            try? FileManager.default.removeItem(at: self.transformURL(teamID))
        }
    }

    /// A team got a new id (package import): its photo files follow.
    func rename(from oldID: UUID, to newID: UUID) {
        queue.async {
            let fileManager: FileManager = FileManager.default
            for (from, to) in [(self.imageURL(oldID), self.imageURL(newID)), (self.transformURL(oldID), self.transformURL(newID))] {
                guard fileManager.fileExists(atPath: from.path) else { continue }
                try? fileManager.removeItem(at: to)
                try? fileManager.moveItem(at: from, to: to)
            }
        }
    }

    private func writeTransform(_ transform: PhotoTransform, for teamID: UUID) {
        if let data = try? JSONEncoder().encode(transform) {
            try? data.write(to: transformURL(teamID), options: .atomic)
        }
    }
}
