//
//  GameCenterComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The resources file against App Store Connect: entries matched by vendor identifier, localizations by
/// locale.
public struct GameCenterComparison: Equatable, Sendable {
    /// Whether the app has Game Center enabled in App Store Connect; without it everything is new.
    public let isEnabled: Bool
    /// The file's entries in its order, then, by kind and identifier, those only App Store Connect has.
    public let entries: [GameCenterEntryComparison]
    /// What was not compared, one line each.
    public let notes: [String]

    /// The pictures App Store Connect has taken and not finished processing, one line each.
    public var problems: [String] {
        entries.flatMap { entry in
            entry.localizations.compactMap { localization in
                localization.pictureProblem.map { state in
                    "\(entry.kind.rawValue) \(entry.vendorIdentifier), \(localization.locale): the picture in "
                        + "App Store Connect is \(state), not \(GameCenterPicture.processedState)"
                }
            }
        }
    }

    public init(bundle: GameCenterBundle, remote: GameCenterRemoteState) {
        isEnabled = remote.isEnabled
        notes = bundle.notes + remote.notes
        var entries = bundle.entries.map { entry in
            let match = remote.entries.first { $0.kind == entry.kind && $0.vendorIdentifier == entry.vendorIdentifier }
            guard match == nil, remote.unreadIdentifiers[entry.kind, default: []].contains(entry.vendorIdentifier) else {
                return GameCenterEntryComparison(bundle: entry, remote: match)
            }
            return GameCenterEntryComparison(kind: entry.kind,
                                             vendorIdentifier: entry.vendorIdentifier,
                                             difference: .notCompared)
        }
        for kind in GameCenterKind.allCases {
            let inBundle = Set(bundle.entries.filter { $0.kind == kind }.map(\.vendorIdentifier))
            let read = remote.entries.filter { $0.kind == kind }
            let versions = Dictionary(read.map { ($0.vendorIdentifier, $0.version) }) { first, _ in first }
            let unread = remote.unreadIdentifiers[kind, default: []]
            for identifier in Set(versions.keys).union(unread).subtracting(inBundle).sorted() {
                entries.append(GameCenterEntryComparison(kind: kind,
                                                         vendorIdentifier: identifier,
                                                         difference: .onlyRemote,
                                                         version: versions[identifier].flatMap(\.self)))
            }
        }
        self.entries = entries
    }

    /// Each attribute of `new` that `old` holds otherwise, `name: old → new`. An attribute the file does not
    /// hold is not compared; none is when either side is missing.
    static func changes(from old: [String: GameCenterValue]?, to new: [String: GameCenterValue]?) -> [String] {
        // swiftlint:disable:previous discouraged_optional_collection - nil (no such entry) is not empty
        guard let old, let new else {
            return []
        }
        return new.sorted { $0.key < $1.key }.compactMap { key, value in
            let stored = old[key] ?? .none
            return stored.matches(value) ? nil : "\(key): \(stored.shown) → \(value.shown)"
        }
    }
}
