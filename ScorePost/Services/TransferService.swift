//
//  TransferService.swift
//  ScorePost
//
//  Export and import of packages (see TransferPackage). Teams, overlays and sponsors keep their ids, so the
//  layouts, which refer to them by id, still fit after an import. The files get new names on the new device.
//
//  Not part of a package: photos, scores and app settings such as the grid.
//

import Foundation
import SwiftData
import UIKit


struct TransferExportOptions {
    var leagueIDs : Set<UUID>
    var overlays  : Bool
    var sponsors  : Bool
    var fonts     : Bool
}


struct TransferPreview: Identifiable {
    let id       : UUID = UUID()
    let manifest : TransferManifest
    let blobs    : [Data]
}


/// Where a package arrives (Files, "Open in", AirDrop): the root view shows the import sheet.
@MainActor @Observable
final class TransferInbox {
    static let shared = TransferInbox()

    var preview : TransferPreview?
    var message : String?

    func open(_ url: URL) {
        let scoped: Bool = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let result: (TransferManifest, [Data]) = try TransferContainer.read(from: url)
            preview = TransferPreview(manifest: result.0, blobs: result.1)
        } catch {
            message = error.localizedDescription
        }
    }
}


@MainActor
enum TransferService {
    /// Posted after an import, so the editor reloads the stored layouts.
    static let importedNotification: Notification.Name = Notification.Name("ScorePost.libraryImported")

    private static let settingKeys: [String] = ["ScorePost.looks", "ScorePost.textOffsets", "ScorePost.gameDaySetups", "ScorePost.player"]
    private static let dateKey: String       = "ScorePost.gameDayDate"
    private static let homeKey: String       = "ScorePost.homeTeamID"
    private static let awayKey: String       = "ScorePost.awayTeamID"

    // MARK: Export

    /// Writes the package to a temporary file and returns its URL.
    static func export(_ options: TransferExportOptions, context: ModelContext) throws -> URL {
        var manifest: TransferManifest = TransferManifest()
        var blobs: [Data] = []

        func addBlob(_ data: Data?) -> Int? {
            guard let data, !data.isEmpty else { return nil }
            blobs.append(data)
            return blobs.count - 1
        }

        let leagueOrder: [SortDescriptor<League>] = [SortDescriptor(\League.sortOrder), SortDescriptor(\League.createdAt)]
        let leagues: [League] = (try? context.fetch(FetchDescriptor<League>(sortBy: leagueOrder))) ?? []
        let teams: [Team]     = (try? context.fetch(FetchDescriptor<Team>(sortBy: [SortDescriptor(\Team.name)]))) ?? []

        for league in leagues where options.leagueIDs.contains(league.id) {
            var entry: TransferLeague = TransferLeague(id: league.id, name: league.name, sortOrder: league.sortOrder,
                                                       icon: addBlob(LogoStore.shared.data(named: league.iconFileName)),
                                                       teams: [], settings: [:], gameDayDate: nil)
            let own: [Team] = teams.filter { $0.leagueID == league.id }
            for team in own {
                let logo: Int? = addBlob(LogoStore.shared.data(named: team.logoFileName))
                entry.teams.append(TransferTeam(id: team.id, name: team.name, city: team.city, logo: logo))
            }
            for base in settingKeys {
                if let data = UserDefaults.standard.data(forKey: LeagueScope.key(base, league: league.id)) {
                    entry.settings[base] = data
                }
            }
            entry.gameDayDate = UserDefaults.standard.object(forKey: LeagueScope.key(dateKey, league: league.id)) as? Double
            entry.homeTeam    = UserDefaults.standard.string(forKey: LeagueScope.key(homeKey, league: league.id)).flatMap { UUID(uuidString: $0) }
            entry.awayTeam    = UserDefaults.standard.string(forKey: LeagueScope.key(awayKey, league: league.id)).flatMap { UUID(uuidString: $0) }
            manifest.leagues.append(entry)
        }

        if options.overlays {
            let masks: [MaskItem] = (try? context.fetch(FetchDescriptor<MaskItem>(sortBy: [SortDescriptor(\MaskItem.name)]))) ?? []
            for mask in masks {
                guard let data = try? Data(contentsOf: MaskStore.shared.url(for: mask.fileName)),
                      let index = addBlob(data) else { continue }
                manifest.overlays.append(TransferOverlay(id: mask.id, name: mask.name, file: index,
                                                         format: mask.formatRaw, orientation: mask.orientationRaw,
                                                         box: [mask.boxX, mask.boxY, mask.boxW, mask.boxH]))
            }
        }

        if options.sponsors {
            let sponsors: [Sponsor] = (try? context.fetch(FetchDescriptor<Sponsor>(sortBy: [SortDescriptor(\Sponsor.name)]))) ?? []
            for sponsor in sponsors {
                guard let index = addBlob(LogoStore.shared.data(named: sponsor.fileName)) else { continue }
                manifest.sponsors.append(TransferSponsor(id: sponsor.id, name: sponsor.name, file: index))
            }
        }

        if options.sponsors {
            // Own icons travel with the sponsor logos (Game Day texts refer to them by id)
            let icons: [IconItem] = (try? context.fetch(FetchDescriptor<IconItem>(sortBy: [SortDescriptor(\IconItem.name)]))) ?? []
            var list: [TransferIcon] = []
            for icon in icons {
                guard let index = addBlob(LogoStore.shared.data(named: icon.fileName)) else { continue }
                list.append(TransferIcon(id: icon.id, name: icon.name, file: index))
            }
            if !list.isEmpty { manifest.icons = list }
        }

        if options.fonts {
            for font in FontManager.shared.fonts {
                guard let data = FontManager.shared.fontData(for: font), let index = addBlob(data) else { continue }
                if !manifest.fonts.contains(where: { $0.fileName == font.fileName }) {
                    manifest.fonts.append(TransferFont(fileName: font.fileName, file: index))
                }
            }
        }

        let url: URL = FileManager.default.temporaryDirectory.appendingPathComponent("ScorePost.scorepost")
        try? FileManager.default.removeItem(at: url)
        try TransferContainer.write(manifest, blobs: blobs, to: url)
        return url
    }

    // MARK: Import

    private static func normalized(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// A league that exists on this device under another id becomes the imported one: its id changes, and
    /// everything that hangs on the old id follows (teams, the halftime/final photos, the scores).
    private static func adoptLeagueID(_ league: League, newID: UUID, teams: [Team]) {
        let oldID: UUID = league.id
        guard oldID != newID else { return }
        for team in teams where team.leagueID == oldID { team.leagueID = newID }

        let defaults: UserDefaults = UserDefaults.standard
        if let scores = defaults.object(forKey: LeagueScope.key("ScorePost.scores", league: oldID)) {
            defaults.set(scores, forKey: LeagueScope.key("ScorePost.scores", league: newID))
        }
        for base in LeagueScope.leagueKeys + [dateKey] {
            defaults.removeObject(forKey: LeagueScope.key(base, league: oldID))
        }

        let fileManager: FileManager = FileManager.default
        let root: URL   = AppDirectories.subdirectory("SessionPhotos")
        let from: URL   = root.appendingPathComponent(oldID.uuidString, isDirectory: true)
        let to: URL     = root.appendingPathComponent(newID.uuidString, isDirectory: true)
        if fileManager.fileExists(atPath: from.path) {
            try? fileManager.removeItem(at: to)
            try? fileManager.moveItem(at: from, to: to)
        }

        league.id = newID
        if LeagueScope.current == oldID { LeagueScope.setCurrent(newID) }
    }

    /// Points the stored looks of all leagues to the ids that replace skipped or renamed overlays and sponsors.
    private static func rewriteLooks(_ replacedIDs: [UUID: UUID], context: ModelContext) {
        guard !replacedIDs.isEmpty else { return }
        let leagues: [League] = (try? context.fetch(FetchDescriptor<League>())) ?? []
        let masks: [MaskItem] = (try? context.fetch(FetchDescriptor<MaskItem>())) ?? []

        for league in leagues {
            let key: String = LeagueScope.key("ScorePost.looks", league: league.id)
            guard let data: Data = UserDefaults.standard.data(forKey: key),
                  var looks: [String: KindLook] = try? JSONDecoder().decode([String: KindLook].self, from: data)
            else { continue }

            var changed: Bool = false
            for kind: String in Array(looks.keys) {
                guard var look: KindLook = looks[kind] else { continue }
                let before: KindLook = look
                if let id: UUID = look.sponsorID, let replacement: UUID = replacedIDs[id] { look.sponsorID = replacement }
                if let id: UUID = look.sponsor2ID, let replacement: UUID = replacedIDs[id] { look.sponsor2ID = replacement }
                if case .custom(let ref) = look.mask,
                   let replacement: UUID = replacedIDs[ref.id],
                   let mask: MaskItem = masks.first(where: { (item: MaskItem) -> Bool in item.id == replacement }) {
                    look.mask = .custom(MaskRef(mask))
                }
                if look != before {
                    looks[kind] = look
                    changed = true
                }
            }
            if changed, let encoded: Data = try? JSONEncoder().encode(looks) {
                UserDefaults.standard.set(encoded, forKey: key)
            }
        }
    }

    /// Adds the content of a package. `overwrite`: items that exist already (same id) are replaced by the
    /// imported ones, otherwise they are left as they are. Returns a short report for the user.
    static func apply(_ preview: TransferPreview, overwrite: Bool, context: ModelContext) -> String {
        let manifest: TransferManifest = preview.manifest
        let blobs: [Data] = preview.blobs
        var added: Int = 0
        var updated: Int = 0
        var skipped: Int = 0
        var failed: Int = 0

        func blob(_ index: Int?) -> Data? {
            guard let index, index >= 0, index < blobs.count else { return nil }
            return blobs[index]
        }
        /// Stores image data under a new file name (nil if it is not an image).
        func storeLogo(_ index: Int?) -> String? {
            guard let data = blob(index), UIImage(data: data) != nil else { return nil }
            return try? LogoStore.shared.save(pngData: data)
        }

        let existingLeagues: [League]  = (try? context.fetch(FetchDescriptor<League>())) ?? []
        let existingTeams: [Team]      = (try? context.fetch(FetchDescriptor<Team>())) ?? []
        var leaguesByID: [UUID: League] = [:]
        for league in existingLeagues { leaguesByID[league.id] = league }
        var teamsByID: [UUID: Team] = [:]
        for team in existingTeams { teamsByID[team.id] = team }
        var nextOrder: Int = (existingLeagues.map { $0.sortOrder }.max() ?? -1) + 1

        // Two devices that were set up separately have different ids for "the same" league, team, overlay
        // or sponsor. Such items are matched by their name instead, and the imported id is adopted.
        let importedLeagueIDs: Set<UUID> = Set(manifest.leagues.map { $0.id })
        var claimedLeagues: Set<UUID> = []

        for entry in manifest.leagues {
            var found: League? = leaguesByID[entry.id]
            var adopting: Bool = false
            if found == nil {
                var match: League?
                let wanted: String = normalized(entry.name)
                for candidate in existingLeagues {
                    guard !importedLeagueIDs.contains(candidate.id), !claimedLeagues.contains(candidate.id) else { continue }
                    if normalized(candidate.name) == wanted { match = candidate; break }
                }
                if let match {
                    if !overwrite { claimedLeagues.insert(match.id); skipped += 1; continue }
                    found     = match
                    adopting  = true
                }
            }

            let league: League
            var takeSettings: Bool = overwrite
            if let found {
                league = found
                if adopting {
                    claimedLeagues.insert(found.id)
                    adoptLeagueID(found, newID: entry.id, teams: existingTeams)
                    leaguesByID[entry.id] = found
                }
                if overwrite {
                    league.name = entry.name
                    if let file = storeLogo(entry.icon) {
                        LogoStore.shared.delete(league.iconFileName)
                        league.iconFileName = file
                    }
                    updated += 1
                } else {
                    skipped += 1
                }
            } else {
                league = League(name: entry.name, iconFileName: storeLogo(entry.icon) ?? "", sortOrder: nextOrder)
                league.id = entry.id
                nextOrder += 1
                context.insert(league)
                leaguesByID[entry.id] = league
                takeSettings = true
                added += 1
            }

            let importedTeamIDs: Set<UUID> = Set(entry.teams.map { $0.id })
            var claimedTeams: Set<UUID> = []
            for item in entry.teams {
                var known: Team? = teamsByID[item.id]
                if known == nil {
                    // Same team, other id: same name and city in this league
                    var match: Team?
                    let wantedName: String = normalized(item.name)
                    let wantedCity: String = normalized(item.city)
                    for candidate in teamsByID.values {
                        guard candidate.leagueID == league.id else { continue }
                        guard !importedTeamIDs.contains(candidate.id), !claimedTeams.contains(candidate.id) else { continue }
                        if normalized(candidate.name) == wantedName && normalized(candidate.city) == wantedCity {
                            match = candidate
                            break
                        }
                    }
                    if let match {
                        claimedTeams.insert(match.id)
                        if overwrite {
                            teamsByID[match.id] = nil
                            GameDayPhotoStore.shared.rename(from: match.id, to: item.id)
                            match.id = item.id
                            teamsByID[item.id] = match
                            known = match
                        } else {
                            skipped += 1
                            continue
                        }
                    }
                }
                if let team = known {
                    if overwrite {
                        team.name     = item.name
                        team.city     = item.city
                        team.leagueID = league.id
                        if let file = storeLogo(item.logo) {
                            LogoStore.shared.delete(team.logoFileName)
                            team.logoFileName = file
                        }
                        updated += 1
                    } else {
                        skipped += 1
                    }
                } else if let file = storeLogo(item.logo) {
                    let team: Team = Team(name: item.name, city: item.city, logoFileName: file, leagueID: league.id)
                    team.id = item.id
                    context.insert(team)
                    teamsByID[item.id] = team
                    added += 1
                } else {
                    failed += 1
                }
            }

            if takeSettings {
                for (base, data) in entry.settings where settingKeys.contains(base) {
                    UserDefaults.standard.set(data, forKey: LeagueScope.key(base, league: league.id))
                }
                // The same teams are selected again, so the positions stored for the home team apply right away
                if let home = entry.homeTeam, teamsByID[home] != nil {
                    UserDefaults.standard.set(home.uuidString, forKey: LeagueScope.key(homeKey, league: league.id))
                }
                if let away = entry.awayTeam, teamsByID[away] != nil {
                    UserDefaults.standard.set(away.uuidString, forKey: LeagueScope.key(awayKey, league: league.id))
                }
                if let date = entry.gameDayDate {
                    UserDefaults.standard.set(date, forKey: LeagueScope.key(dateKey, league: league.id))
                }
            }
        }

        // Ids that are not used after this import (a skipped duplicate, or an entry that got another id), mapped to
        // the id that replaces them. The stored looks are rewritten at the end, so they do not lose their overlay
        // or sponsor.
        var replacedIDs: [UUID: UUID] = [:]

        if !manifest.overlays.isEmpty {
            let existing: [MaskItem] = (try? context.fetch(FetchDescriptor<MaskItem>())) ?? []
            var byID: [UUID: MaskItem] = [:]
            for mask in existing { byID[mask.id] = mask }
            let importedMaskIDs: Set<UUID> = Set(manifest.overlays.map { $0.id })
            var claimedMasks: Set<UUID> = []
            var handledMasks: [String: UUID] = [:]
            func maskKey(_ name: String, _ format: String, _ orientation: String) -> String {
                normalized(name) + "|" + format + "|" + orientation
            }
            for item in manifest.overlays {
                guard let data = blob(item.file), item.box.count == 4, UIImage(data: data) != nil else { failed += 1; continue }
                let box: NormalizedRect = NormalizedRect(x: item.box[0], y: item.box[1], width: item.box[2], height: item.box[3])
                let wantedKey: String = maskKey(item.name, item.format, item.orientation)
                var known: MaskItem? = byID[item.id]
                if known == nil {
                    // Same name, format and orientation: the same overlay, never added a second time (also not when
                    // the package or this device already holds it twice)
                    if let kept: UUID = handledMasks[wantedKey] { replacedIDs[item.id] = kept; skipped += 1; continue }
                    var duplicateOf: UUID?
                    for candidate in existing where !claimedMasks.contains(candidate.id) {
                        if maskKey(candidate.name, candidate.formatRaw, candidate.orientationRaw) == wantedKey {
                            if importedMaskIDs.contains(candidate.id) { duplicateOf = candidate.id } else { known = candidate }
                            break
                        }
                    }
                    if let kept: UUID = duplicateOf { handledMasks[wantedKey] = kept; replacedIDs[item.id] = kept; skipped += 1; continue }
                    if let known { claimedMasks.insert(known.id) }
                }
                let finalID: UUID = (!overwrite ? known?.id : nil) ?? item.id
                handledMasks[wantedKey] = finalID
                if let mask = known, mask.id != item.id {
                    replacedIDs[overwrite ? mask.id : item.id] = finalID
                }
                if let mask = known {
                    guard overwrite else { skipped += 1; continue }
                    mask.id = item.id
                    if let file = try? MaskStore.shared.save(pngData: data) {
                        MaskStore.shared.delete(mask.fileName)
                        mask.fileName = file
                    }
                    mask.name           = item.name
                    mask.formatRaw      = item.format
                    mask.orientationRaw = item.orientation
                    mask.box            = box
                    updated += 1
                } else if let file = try? MaskStore.shared.save(pngData: data) {
                    let mask: MaskItem = MaskItem(name: item.name, fileName: file,
                                                  format: CanvasFormat(rawValue: item.format) ?? .portrait4x5,
                                                  orientation: LayoutOrientation(rawValue: item.orientation) ?? .horizontal,
                                                  box: box)
                    mask.id = item.id
                    context.insert(mask)
                    added += 1
                } else {
                    failed += 1
                }
            }
        }

        if !manifest.sponsors.isEmpty {
            let existing: [Sponsor] = (try? context.fetch(FetchDescriptor<Sponsor>())) ?? []
            var byID: [UUID: Sponsor] = [:]
            for sponsor in existing { byID[sponsor.id] = sponsor }
            let importedSponsorIDs: Set<UUID> = Set(manifest.sponsors.map { $0.id })
            var claimedSponsors: Set<UUID> = []
            var handledSponsors: [String: UUID] = [:]
            for item in manifest.sponsors {
                let wanted: String = normalized(item.name)
                var known: Sponsor? = byID[item.id]
                if known == nil {
                    // Same name: the same sponsor, never added a second time
                    if let kept: UUID = handledSponsors[wanted] { replacedIDs[item.id] = kept; skipped += 1; continue }
                    var duplicateOf: UUID?
                    for candidate in existing where !claimedSponsors.contains(candidate.id) {
                        if normalized(candidate.name) == wanted {
                            if importedSponsorIDs.contains(candidate.id) { duplicateOf = candidate.id } else { known = candidate }
                            break
                        }
                    }
                    if let kept: UUID = duplicateOf { handledSponsors[wanted] = kept; replacedIDs[item.id] = kept; skipped += 1; continue }
                    if let known { claimedSponsors.insert(known.id) }
                }
                let finalID: UUID = (!overwrite ? known?.id : nil) ?? item.id
                handledSponsors[wanted] = finalID
                if let sponsor = known, sponsor.id != item.id {
                    replacedIDs[overwrite ? sponsor.id : item.id] = finalID
                }
                if let sponsor = known {
                    guard overwrite else { skipped += 1; continue }
                    sponsor.id = item.id
                    if let file = storeLogo(item.file) {
                        LogoStore.shared.delete(sponsor.fileName)
                        sponsor.fileName = file
                    }
                    sponsor.name = item.name
                    updated += 1
                } else if let file = storeLogo(item.file) {
                    let sponsor: Sponsor = Sponsor(name: item.name, fileName: file)
                    sponsor.id = item.id
                    context.insert(sponsor)
                    added += 1
                } else {
                    failed += 1
                }
            }
        }

        if let importedIcons = manifest.icons, !importedIcons.isEmpty {
            let existing: [IconItem] = (try? context.fetch(FetchDescriptor<IconItem>())) ?? []
            var byID: [UUID: IconItem] = [:]
            for icon in existing { byID[icon.id] = icon }
            for item in importedIcons {
                guard let data = blob(item.file), UIImage(data: data) != nil else { failed += 1; continue }
                if let known = byID[item.id] {
                    // The same icon (same id): replaced only on "Overwrite"
                    guard overwrite else { skipped += 1; continue }
                    known.name = item.name
                    _ = try? LogoStore.shared.save(pngData: data, as: known.fileName)
                    updated += 1
                } else if let sameName = existing.first(where: { normalized($0.name) == normalized(item.name) && $0.id != item.id }) {
                    // Same name under another id: the same icon, never added a second time. On "Overwrite" the device
                    // adopts the imported id, so the styles of the package find the icon.
                    guard overwrite else { skipped += 1; continue }
                    LogoStore.shared.delete(sameName.fileName)
                    byID[sameName.id] = nil
                    sameName.id = item.id
                    byID[item.id] = sameName
                    _ = try? LogoStore.shared.save(pngData: data, as: sameName.fileName)
                    updated += 1
                } else {
                    let icon: IconItem = IconItem(name: item.name)
                    icon.id = item.id
                    if (try? LogoStore.shared.save(pngData: data, as: icon.fileName)) != nil {
                        context.insert(icon)
                        byID[icon.id] = icon
                        added += 1
                    } else {
                        failed += 1
                    }
                }
            }
        }

        for item in manifest.fonts {
            guard let data = blob(item.file) else { failed += 1; continue }
            switch FontManager.shared.installFont(data: data, fileName: item.fileName, replace: overwrite) {
                case .added   : added += 1
                case .updated : updated += 1
                case .skipped : skipped += 1
                case .invalid : failed += 1
            }
        }

        rewriteLooks(replacedIDs, context: context)

        try? context.save()
        NotificationCenter.default.post(name: importedNotification, object: nil)

        var parts: [String] = ["\(added) added"]
        if updated > 0 { parts.append("\(updated) overwritten") }
        if skipped > 0 { parts.append("\(skipped) kept as they were") }
        if failed  > 0 { parts.append("\(failed) could not be imported") }
        return "Import finished: " + parts.joined(separator: ", ") + "."
    }
}
