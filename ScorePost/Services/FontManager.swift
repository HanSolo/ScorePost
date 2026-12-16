//
//  FontManager.swift
//  ScorePost
//
//  Two kinds of fonts, both registered for the running process (no Info.plist entries needed):
//  - built-in: .ttf/.otf files shipped inside the app (Resources/Fonts), cannot be removed,
//  - imported: files the user adds, copied into Application Support/Fonts.
//  Registration is repeated on launch.
//

import Foundation
import CoreText
import Observation


struct UserFont: Identifiable, Hashable {
    let postScriptName : String
    let displayName    : String
    let fileName       : String
    var isBundled      : Bool = false
    var id: String { postScriptName }
}


enum FontError: LocalizedError {
    case invalidFont

    var errorDescription: String? { "This file does not contain a usable font." }
}


@Observable
final class FontManager {
    static let shared = FontManager()

    /// Fonts the user imported (can be removed).
    private(set) var fonts: [UserFont] = []
    /// Fonts shipped with the app.
    private(set) var bundledFonts: [UserFont] = []

    /// Everything the font picker offers: built-in first, then imported (a font present in both is listed once).
    var allFonts: [UserFont] {
        let known = Set(bundledFonts.map(\.postScriptName))
        return bundledFonts + fonts.filter { !known.contains($0.postScriptName) }
    }

    private let directory = AppDirectories.subdirectory("Fonts")

    /// Registers every font file in the fonts folder. Call once at launch.
    func registerAll() {
        registerBundled()

        var found: [UserFont] = []
        let urls = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for url in urls where ["ttf", "otf"].contains(url.pathExtension.lowercased()) {
            found.append(contentsOf: register(url))
        }
        fonts = found.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    /// Registers the font files inside the app bundle (wherever Xcode put them).
    private func registerBundled() {
        guard let root = Bundle.main.resourceURL,
              let walker = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil) else { return }
        var found: [UserFont] = []
        for case let url as URL in walker where ["ttf", "otf"].contains(url.pathExtension.lowercased()) {
            found.append(contentsOf: register(url, bundled: true))
        }
        bundledFonts = found.sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    func importFont(from url: URL) throws {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let destination = directory.appendingPathComponent(url.lastPathComponent)
        if FileManager.default.fileExists(atPath: destination.path) {
            _ = CTFontManagerUnregisterFontsForURL(destination as CFURL, .process, nil)
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: url, to: destination)

        let registered = register(destination)
        guard !registered.isEmpty else {
            try? FileManager.default.removeItem(at: destination)
            throw FontError.invalidFont
        }
        registerAll()
    }

    /// The file of an imported font (for the export of a package).
    func fontData(for font: UserFont) -> Data? {
        try? Data(contentsOf: directory.appendingPathComponent(font.fileName))
    }

    enum InstallResult { case added, updated, skipped, invalid }

    /// Installs a font from a package. An existing file with the same name is only replaced if `replace`.
    func installFont(data: Data, fileName: String, replace: Bool) -> InstallResult {
        let name: String = (fileName as NSString).lastPathComponent
        guard ["ttf", "otf"].contains((name as NSString).pathExtension.lowercased()) else { return .invalid }
        let destination: URL = directory.appendingPathComponent(name)
        let exists: Bool = FileManager.default.fileExists(atPath: destination.path)
        if exists && !replace { return .skipped }
        if exists {
            _ = CTFontManagerUnregisterFontsForURL(destination as CFURL, .process, nil)
            try? FileManager.default.removeItem(at: destination)
        }
        do { try data.write(to: destination, options: .atomic) } catch { return .invalid }
        if register(destination).isEmpty {
            try? FileManager.default.removeItem(at: destination)
            return .invalid
        }
        registerAll()
        return exists ? .updated : .added
    }

    func remove(_ font: UserFont) {
        let url = directory.appendingPathComponent(font.fileName)
        _ = CTFontManagerUnregisterFontsForURL(url as CFURL, .process, nil)
        try? FileManager.default.removeItem(at: url)
        registerAll()
    }

    private func register(_ url: URL, bundled: Bool = false) -> [UserFont] {
        // An error for "already registered" is harmless, so it is ignored.
        _ = CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)

        let descriptors = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor]) ?? []
        return descriptors.compactMap { descriptor in
            guard let postScript = CTFontDescriptorCopyAttribute(descriptor, kCTFontNameAttribute) as? String else { return nil }
            let display = (CTFontDescriptorCopyAttribute(descriptor, kCTFontDisplayNameAttribute) as? String) ?? postScript
            return UserFont(postScriptName: postScript, displayName: display, fileName: url.lastPathComponent, isBundled: bundled)
        }
    }
}
