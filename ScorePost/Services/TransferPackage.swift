//
//  TransferPackage.swift
//  ScorePost
//
//  The file format of a ScorePost package (.scorepost), used to move leagues, teams, overlays, sponsors,
//  fonts and layouts to another device. One single file, no zip library needed:
//
//      "SPK1"  |  8 bytes: length of the manifest (big endian)  |  manifest (JSON)  |  blob 0, blob 1, ...
//
//  The manifest lists everything and refers to the images and fonts by the index of their blob.
//  `blobSizes` holds the size of each blob, so the reader can cut them out again.
//

import Foundation


struct TransferTeam: Codable {
    var id   : UUID
    var name : String
    var city : String
    var logo : Int?
}


struct TransferLeague: Codable {
    var id          : UUID
    var name        : String
    var sortOrder   : Int
    var icon        : Int?
    var teams       : [TransferTeam]
    /// The stored layouts of this league as they are in UserDefaults (looks, positions, Game Day setups).
    var settings    : [String: Data]
    var gameDayDate : Double?
    /// The home and away team that were selected in this league (packages from before this field have none).
    var homeTeam    : UUID?
    var awayTeam    : UUID?
}


struct TransferOverlay: Codable {
    var id          : UUID
    var name        : String
    var file        : Int
    var format      : String
    var orientation : String
    /// Content box: x, y, width, height.
    var box         : [Double]
}


struct TransferSponsor: Codable {
    var id   : UUID
    var name : String
    var file : Int
}


struct TransferIcon: Codable {
    var id   : UUID
    var name : String
    var file : Int
}


struct TransferFont: Codable {
    var fileName : String
    var file     : Int
}


struct TransferManifest: Codable {
    var format    : Int                 = 1
    var created   : Date                = Date()
    var leagues   : [TransferLeague]    = []
    var overlays  : [TransferOverlay]   = []
    var sponsors  : [TransferSponsor]   = []
    /// Own icons (packages from before this field have none).
    var icons     : [TransferIcon]?
    var fonts     : [TransferFont]      = []
    var blobSizes : [Int]               = []
}


enum TransferError: LocalizedError {
    case notAPackage, damaged, newerFormat

    var errorDescription: String? {
        switch self {
            case .notAPackage : return "This file is not a ScorePost package."
            case .damaged     : return "The package is damaged or incomplete."
            case .newerFormat : return "This package was made by a newer version of ScorePost. Update the app first."
        }
    }
}


enum TransferContainer {
    private static let magic: Data = Data("SPK1".utf8)
    static let currentFormat: Int  = 1

    static func write(_ manifest: TransferManifest, blobs: [Data], to url: URL) throws {
        var copy: TransferManifest = manifest
        copy.format    = currentFormat
        copy.blobSizes = blobs.map { $0.count }

        let encoder: JSONEncoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let json: Data = try encoder.encode(copy)

        var out: Data = Data()
        out.append(magic)
        var length: UInt64 = UInt64(json.count)
        var lengthBytes: [UInt8] = []
        for _ in 0..<8 {
            lengthBytes.insert(UInt8(length & 0xFF), at: 0)
            length >>= 8
        }
        out.append(contentsOf: lengthBytes)
        out.append(json)
        for blob in blobs { out.append(blob) }
        try out.write(to: url, options: .atomic)
    }

    static func read(from url: URL) throws -> (TransferManifest, [Data]) {
        let data: Data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count >= 12, data.prefix(4) == magic else { throw TransferError.notAPackage }

        var length: UInt64 = 0
        for index in 4..<12 { length = (length << 8) | UInt64(data[data.startIndex + index]) }
        let jsonEnd: Int = 12 + Int(clamping: length)
        guard jsonEnd <= data.count, length < UInt64(Int.max / 2) else { throw TransferError.damaged }

        let decoder: JSONDecoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let json: Data = data.subdata(in: (data.startIndex + 12)..<(data.startIndex + jsonEnd))
        guard let manifest = try? decoder.decode(TransferManifest.self, from: json) else { throw TransferError.damaged }
        guard manifest.format <= currentFormat else { throw TransferError.newerFormat }

        var blobs: [Data] = []
        var offset: Int = jsonEnd
        for size in manifest.blobSizes {
            guard size >= 0, offset + size <= data.count else { throw TransferError.damaged }
            blobs.append(data.subdata(in: (data.startIndex + offset)..<(data.startIndex + offset + size)))
            offset += size
        }
        return (manifest, blobs)
    }
}
