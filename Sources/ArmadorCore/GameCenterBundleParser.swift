//
//  GameCenterBundleParser.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Reads the document of a `.gamekit` bundle and checks everything that can be checked without the network,
/// so that every problem is told at once and none after a request.
struct GameCenterBundleParser {
    /// The most points one achievement may give, and all of them together: App Store Connect's limits.
    static let maximumPoints: Decimal = 100
    static let maximumTotalPoints: Decimal = 1000

    /// The fields of an entry or a localization that name it, compared as its key and not as attributes.
    private static let keyFields: Set<String> = ["vendorIdentifier", "locale", "localID"]
    private static let narrowNoBreakSpace: Unicode.Scalar = "\u{202F}"
    /// The keys of an activity that Xcode's framework names and armador has no request for.
    private static let unsentKeys: Set<String> = ["gameActivityFallbackURLs", "gameActivityImages"]

    private let resources: [String: TuistJSONValue]
    private var pictureCheck: GameCenterPictureCheck
    private var problems: [String] = []
    private var notes: Set<String> = []

    /// The bundle `data` describes, its picture files' bytes given by `pictureData`, nil for one that is not
    /// there; throws a ``GameCenterBundleError`` with every problem found.
    static func parse(_ data: Data, pictureData: @escaping (String) -> Data?) throws -> GameCenterBundle {
        guard case let .object(document)? = try? JSONDecoder().decode(TuistJSONValue.self, from: data) else {
            throw GameCenterBundleError(problems: ["\(GameCenterBundle.documentName) is not a JSON object"])
        }
        let known = GameCenterBundle.knownVersions.joined(separator: ", ")
        guard case let .object(meta)? = document["meta"], case let .string(version)? = meta["version"] else {
            throw GameCenterBundleError(problems: ["the file gives no meta.version (known: \(known))"])
        }
        // The shape of another version is not known, so nothing read from it could be trusted.
        guard GameCenterBundle.knownVersions.contains(version) else {
            throw GameCenterBundleError(problems: ["meta.version \(version) is not known (known: \(known))"])
        }
        guard case let .object(resources)? = document["resources"] else {
            throw GameCenterBundleError(problems: ["the file has no resources object"])
        }
        var parser = Self(resources: resources, pictureCheck: GameCenterPictureCheck(data: pictureData))
        parser.checkKinds(document: document)
        let entries = parser.linked(GameCenterKind.allCases.flatMap { parser.entries(of: $0) })
        let problems = parser.problems + parser.pictureCheck.problems
        guard problems.isEmpty else {
            throw GameCenterBundleError(problems: problems)
        }
        return GameCenterBundle(entries: entries, notes: parser.notes.sorted())
    }

    /// Names whatever the file holds that armador does not read.
    private mutating func checkKinds(document: [String: TuistJSONValue]) {
        for key in Self.unsentKeys.sorted() where resources[key].map(Self.isEmpty) == false {
            problems.append("\(key): armador does not send it yet")
        }
        let known = Set(GameCenterKind.allCases.flatMap { [$0.entriesKey, $0.localizationsKey, $0.imagesKey] })
            .union(Self.unsentKeys)
            .union([GameCenterActivityLinks.key])
        let unknown = resources.filter { !known.contains($0.key) }
            .merging(document.filter { !["meta", "resources"].contains($0.key) }) { first, _ in first }
        for (key, value) in unknown.sorted(by: { $0.key < $1.key }) where !Self.isEmpty(value) {
            problems.append("\(key): this kind of resource is not supported (achievements and leaderboards are)")
        }
    }

    /// The entries, each activity with its links to leaderboards.
    private mutating func linked(_ entries: [GameCenterEntry]) -> [GameCenterEntry] {
        let identifiers = Dictionary(grouping: entries, by: \.kind).mapValues { Set($0.map(\.vendorIdentifier)) }
        let links = GameCenterActivityLinks(resources[GameCenterActivityLinks.key],
                                            activities: identifiers[.activity] ?? [],
                                            leaderboards: identifiers[.leaderboard] ?? [])
        problems += links.problems
        let uses = Dictionary(grouping: links.leaderboards.values.flatMap(\.self)) { $0 }.filter { $0.value.count > 1 }
        for (leaderboard, activities) in uses {
            notes.insert("leaderboard \(leaderboard): linked to \(activities.count) activities; App Store Connect's interface "
                + "gives a leaderboard one")
        }
        return entries.map { $0.kind == .activity ? $0.with(links: links.leaderboards[$0.vendorIdentifier] ?? []) : $0 }
    }

    private mutating func entries(of kind: GameCenterKind) -> [GameCenterEntry] {
        let localizations = localizations(of: kind)
        var defaultPictures = kind == .activity ? defaultPictures(of: kind) : [:]
        var entries: [GameCenterEntry] = []
        var identifiers: Set<String> = []
        for (index, fields) in objects(resources[kind.entriesKey], at: kind.entriesKey).enumerated() {
            guard case let .string(identifier)? = fields["vendorIdentifier"], !identifier.isEmpty else {
                problems.append("\(kind.rawValue) number \(index + 1): vendorIdentifier is missing")
                continue
            }
            let name = "\(kind.rawValue) \(identifier)"
            guard identifiers.insert(identifier).inserted else {
                problems.append("\(name): the vendorIdentifier is used twice")
                continue
            }
            let attributes = attributes(of: fields, kind: kind, isLocalization: false, name: name)
            if localizations[identifier, default: []].isEmpty {
                problems.append("\(name): it has no localization")
            }
            let picture = defaultPictures.removeValue(forKey: identifier)
            // Xcode's editor adds no activity without one.
            if picture == nil, kind == .activity {
                problems.append("\(name): it has no default picture")
            }
            let entry = GameCenterEntry(kind: kind,
                                        vendorIdentifier: identifier,
                                        attributes: attributes,
                                        localizations: localizations[identifier] ?? [],
                                        picture: picture.flatMap(\.self))
            problems += GameCenterEntryRules.problems(of: entry).map { "\(name): \($0)" }
            notes.formUnion(GameCenterEntryRules.notes(of: entry).map { "\(name): \($0)" })
            entries.append(entry)
        }
        if let problem = GameCenterEntryRules.countProblem(entries.count, of: kind) {
            problems.append(problem)
        }
        if let note = GameCenterEntryRules.countNote(entries.count, of: kind) {
            notes.insert(note)
        }
        for identifier in localizations.keys.sorted() where !identifiers.contains(identifier) {
            problems.append("\(kind.localizationsKey): no \(kind.rawValue) has the vendorIdentifier \(identifier)")
        }
        for identifier in defaultPictures.keys.sorted() where !identifiers.contains(identifier) {
            problems.append("\(kind.imagesKey): no \(kind.rawValue) has the vendorIdentifier \(identifier)")
        }
        if kind == .achievement {
            checkPoints(entries)
        }
        return entries
    }

    private mutating func checkPoints(_ achievements: [GameCenterEntry]) {
        var total: Decimal = 0
        for achievement in achievements {
            guard case let .number(points)? = achievement.attributes["points"] else {
                continue
            }
            total += points
            if points < 0 || points > Self.maximumPoints {
                problems.append("achievement \(achievement.vendorIdentifier): \(points) points, "
                    + "outside 0 to \(Self.maximumPoints)")
            } else if Int("\(points)") == nil {
                problems.append("achievement \(achievement.vendorIdentifier): \(points) points, not a whole number")
            }
        }
        if total > Self.maximumTotalPoints {
            problems.append("achievements: \(total) points in total, over the limit of \(Self.maximumTotalPoints)")
        }
    }

    /// The localizations by the vendor identifier they are keyed to, each with its picture.
    private mutating func localizations(of kind: GameCenterKind) -> [String: [GameCenterLocalization]] {
        var pictures = kind == .activity ? [:] : pictures(of: kind)
        var result: [String: [GameCenterLocalization]] = [:]
        for (identifier, value) in keyed(kind.localizationsKey) {
            var locales: Set<String> = []
            for fields in objects(value, at: "\(kind.localizationsKey) \(identifier)") {
                guard case let .string(locale)? = fields["locale"], !locale.isEmpty else {
                    problems.append("\(kind.rawValue) \(identifier): a localization has no locale")
                    continue
                }
                let name = "\(kind.rawValue) \(identifier), \(locale)"
                guard locales.insert(locale).inserted else {
                    problems.append("\(name): the locale is there twice")
                    continue
                }
                // A note: only the first interface version's description points at the table, and a locale
                // refused here wrongly would leave a valid file with no way through.
                if let note = GameCenterEntryRules.localeProblem(locale) {
                    notes.insert("\(name): \(note)")
                }
                let attributes = attributes(of: fields, kind: kind, isLocalization: true, name: name)
                let picture = pictures.removeValue(forKey: "\(identifier)-\(locale)")
                // The help page of leaderboards calls a leaderboard's picture optional; an achievement's is not.
                if picture == nil, kind == .achievement {
                    problems.append("\(name): it has no picture")
                }
                result[identifier, default: []].append(GameCenterLocalization(locale: locale,
                                                                              attributes: attributes,
                                                                              picture: picture.flatMap(\.self)))
            }
        }
        for key in pictures.keys.sorted() {
            problems.append("\(kind.imagesKey): no \(kind.rawValue) localization matches the key \(key)")
        }
        return result
    }

    /// The picture of each `<vendorIdentifier>-<locale>` key; nil for one already told as a problem.
    private mutating func pictures(of kind: GameCenterKind) -> [String: GameCenterPicture?] {
        var result: [String: GameCenterPicture?] = [:]
        for (key, value) in keyed(kind.imagesKey) {
            let name = "\(kind.imagesKey) \(key)"
            let files = objects(value, at: name)
            if files.isEmpty {
                continue
            }
            result.updateValue(nil, forKey: key)
            guard files.count == 1 else {
                problems.append("\(name): \(files.count) pictures, where one is expected")
                continue
            }
            if let path = picturePath(in: files[0], name: name) {
                result.updateValue(pictureCheck.picture(at: path, key: name), forKey: key)
            }
        }
        return result
    }

    /// The default picture by the vendor identifier of its entry, one object each; nil for one already told as a
    /// problem.
    private mutating func defaultPictures(of kind: GameCenterKind) -> [String: GameCenterPicture?] {
        var result: [String: GameCenterPicture?] = [:]
        for (identifier, value) in keyed(kind.imagesKey) where !Self.isEmpty(value) {
            let name = "\(kind.imagesKey) \(identifier)"
            result.updateValue(nil, forKey: identifier)
            guard case let .object(fields) = value else {
                problems.append("\(name): an object is expected")
                continue
            }
            if let path = picturePath(in: fields, name: name) {
                result.updateValue(pictureCheck.defaultPicture(at: path, key: name), forKey: identifier)
            }
        }
        return result
    }

    /// The path inside the bundle a picture's `fields` name; nil for one that is told as a problem.
    private mutating func picturePath(in fields: [String: TuistJSONValue], name: String) -> String? {
        guard case let .string(path)? = fields["url"], !path.isEmpty else {
            problems.append("\(name): it names no picture file")
            return nil
        }
        guard !path.hasPrefix("/"), !path.split(separator: "/").contains("..") else {
            problems.append("\(name): the picture \(path) is outside the bundle")
            return nil
        }
        return path
    }
}

extension GameCenterBundleParser {
    /// Tells a space in `text` that is not the plain one. App Store Connect refuses a text with "invalid
    /// whitespace characters" and names none: the narrow no-break space is one, so it is a problem, and any
    /// other is a note.
    private mutating func checkSpaces(in text: String, of key: String, name: String) {
        let plain: Set<Unicode.Scalar> = [" ", "\n"]
        let unusual = text.unicodeScalars.filter { $0.properties.isWhitespace && !plain.contains($0) }
        if unusual.contains(Self.narrowNoBreakSpace) {
            problems.append("\(name): \(key) holds a narrow no-break space (U+202F), which App Store Connect refuses")
        } else if let first = unusual.first {
            let code = String(first.value, radix: 16, uppercase: true)
            let padded = String(repeating: "0", count: max(0, 4 - code.count)) + code
            notes.insert("\(name): \(key) holds an unusual space (U+\(padded)); App Store Connect refuses some")
        }
    }

    /// The compared attributes of `fields`, of an entry or of a localization of that kind, each checked against
    /// its shape and the values it takes, and the required ones present.
    private mutating func attributes(of fields: [String: TuistJSONValue],
                                     kind: GameCenterKind,
                                     isLocalization: Bool,
                                     name: String) -> [String: GameCenterValue] {
        let shapes = isLocalization ? kind.localizationAttributes : kind.attributes
        let required = isLocalization ? kind.requiredLocalizationAttributes : kind.requiredAttributes
        let choices = kind.choices
        var result: [String: GameCenterValue] = [:]
        for (key, json) in fields.sorted(by: { $0.key < $1.key }) where !Self.keyFields.contains(key) {
            guard let shape = shapes[key] else {
                if !Self.isEmpty(json) {
                    let place = kind.rawValue + (isLocalization ? " localization" : "")
                    notes.insert("\(place) attribute \(key) is not known to armador and is not compared")
                }
                continue
            }
            let value = GameCenterValue(json: json).normalized(as: shape)
            if !value.isEmpty, !value.has(shape: shape) {
                problems.append("\(name): \(key) has a value of the wrong type, \(value.shown)")
            } else if case let .text(text) = value, !text.isEmpty, let known = choices[key], !known.contains(text) {
                problems.append("\(name): \(key) \(value.shown) is not a value App Store Connect takes "
                    + "(\(known.joined(separator: ", ")))")
            } else if case let .text(text) = value {
                checkSpaces(in: text, of: key, name: name)
            }
            result[key] = value
        }
        for key in required.sorted() where result[key]?.isEmpty ?? true {
            problems.append("\(name): \(key) is missing")
        }
        return result
    }

    /// The object under `key` of the resources, sorted by its own keys; empty when there is none.
    private mutating func keyed(_ key: String) -> [(String, TuistJSONValue)] {
        switch resources[key] {
        case let .object(fields)?:
            return fields.sorted { $0.key < $1.key }
        case let value?:
            if !Self.isEmpty(value) {
                problems.append("\(key): an object is expected")
            }
            return []
        case nil:
            return []
        }
    }

    /// The objects of a list; anything else is a problem at `place`.
    private mutating func objects(_ value: TuistJSONValue?, at place: String) -> [[String: TuistJSONValue]] {
        guard let value, value != .null else {
            return []
        }
        guard case let .array(items) = value else {
            problems.append("\(place): a list is expected")
            return []
        }
        return items.compactMap { item in
            guard case let .object(fields) = item else {
                problems.append("\(place): a list of objects is expected")
                return nil
            }
            return fields
        }
    }
}

extension GameCenterBundleParser {
    private static func isEmpty(_ value: TuistJSONValue) -> Bool {
        switch value {
        case let .array(items):
            items.isEmpty
        case .object,
             .string,
             .null:
            GameCenterValue(json: value).isEmpty
        case .number,
             .bool:
            false
        }
    }
}
