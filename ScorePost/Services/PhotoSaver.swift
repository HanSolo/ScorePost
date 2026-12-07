//
//  PhotoSaver.swift
//  ScorePost
//
//  Saves with add-only permission (NSPhotoLibraryAddUsageDescription). ScorePost never
//  reads the library; photos come in through PhotosPicker, which needs no permission.
//

import UIKit
import Photos


enum PhotoSaverError: LocalizedError {
    case notAuthorized
    case encodingFailed

    var errorDescription: String? {
        switch self {
            case .notAuthorized : return "ScorePost has no permission to add photos. Enable it in Settings > ScorePost > Photos."
            case .encodingFailed: return "The image could not be encoded."
        }
    }
}


enum PhotoSaver {
    static func save(_ image: UIImage, asJPEG: Bool) async throws {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { throw PhotoSaverError.notAuthorized }

        guard let data = asJPEG ? image.jpegData(compressionQuality: 0.95) : image.pngData() else {
            throw PhotoSaverError.encodingFailed
        }

        try await PHPhotoLibrary.shared().performChanges {
            let request = PHAssetCreationRequest.forAsset()
            request.addResource(with: .photo, data: data, options: nil)
        }
    }
}
