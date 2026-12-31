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
    /// App Store Connect's id of the app's Game Center record.
    let detailID: String?
    /// The file's entries in its order, then, by kind and identifier, those only App Store Connect has.
    public let entries: [GameCenterEntryComparison]
    /// What was not compared, one line each.
    public let notes: [String]

    /// The pictures App Store Connect has taken and not finished processing, one line each.
    public var problems: [String] {
        entries.flatMap { entry in
            let name = "\(entry.kind.rawValue) \(entry.vendorIdentifier)"
            let states = [(place: name, state: entry.picture.problem)]
                + entry.localizations.map { (place: "\(name), \($0.locale)", state: $0.pictureProblem) }
            return states.compactMap { place, state in
                state.map { state in
                    "\(place): the picture in App Store Connect is \(state), not \(GameCenterPicture.processedState)"
                        + (Self.pictureAdvice(state: state).map { ": \($0)" } ?? "")
                }
            }
        }
    }

    /// Whether App Store Connect holds everything the file does, every picture processed. What only App Store
    /// Connect has does not count: nothing armador may do would change it.
    public var isSettled: Bool {
        isEnabled && entries.filter { $0.difference != .onlyRemote }.allSatisfy(\.isSettled)
    }

    /// How many of the file's pictures App Store Connect is still processing. One that still reads as
    /// waiting counts on a version armador writes to: a list may lag behind the write.
    public var picturesInProcessing: Int {
        entries.map { entry in
            let pictures = entry.localizations.filter { $0.file != nil }.map(\.pictures)
                + (entry.file == nil ? [] : [entry.picture])
            return pictures.count { $0.isInProcessing(under: entry.version) }
        }
        .reduce(0, +)
    }

    public init(bundle: GameCenterBundle, remote: GameCenterRemoteState) {
        isEnabled = remote.isEnabled
        detailID = remote.detailID
        notes = bundle.notes + remote.notes
        var entries = bundle.entries.map { entry in
            let match = remote.entries.first { $0.kind == entry.kind && $0.vendorIdentifier == entry.vendorIdentifier }
            guard match == nil, remote.unreadIdentifiers[entry.kind, default: []].contains(entry.vendorIdentifier) else {
                let others = remote.entries
                    .filter { $0.vendorIdentifier != entry.vendorIdentifier }
                    .flatMap { other in other.links.map { ($0, other.vendorIdentifier) } }
                return GameCenterEntryComparison(bundle: entry,
                                                 remote: match,
                                                 linkedElsewhere: Dictionary(others) { first, _ in first })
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
        return differing(from: old, to: new).sorted { $0.key < $1.key }.map { key, value in
            "\(key): \((old[key] ?? .none).shown) → \(value.shown)"
        }
    }

    /// What to do about a picture App Store Connect holds in `state`, or nil for a state armador does not know.
    static func pictureAdvice(state: String) -> String? {
        switch state {
        case GameCenterPicture.waitingState:
            "the next --apply sends its bytes"
        case GameCenterPicture.processingState:
            "App Store Connect is still processing it"
        case GameCenterPicture.failedState:
            "delete it there, then --apply sends it again"
        default:
            nil
        }
    }

    /// The attributes of `new` that `old` holds otherwise.
    static func differing(from old: [String: GameCenterValue], to new: [String: GameCenterValue]) -> [String: GameCenterValue] {
        new.filter { !(old[$0.key] ?? .none).matches($0.value) }
    }
}
