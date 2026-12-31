//
//  GameCenterPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador game-center --apply` writes, in order: exactly what a comparison calls new or changed, less
/// what armador may not or cannot write, which it names.
public struct GameCenterPlan: Equatable, Sendable {
    /// The steps, each after those that make what it needs.
    public let steps: [GameCenterWriteStep]
    /// What differs and is left alone, one line each with the reason.
    public let skipped: [String]
    /// The ids the comparison read.
    let ids: GameCenterKnownIDs

    public init(comparison: GameCenterComparison) {
        var draft = Draft(ids: GameCenterKnownIDs(detail: comparison.detailID))
        if !comparison.isEnabled {
            draft.steps.append(.enableGameCenter)
        }
        // The activities last: a link needs to know which leaderboards there are or will be.
        for entry in comparison.entries where entry.kind != .activity {
            draft.add(entry)
        }
        for entry in comparison.entries where entry.kind == .activity {
            draft.add(entry)
        }
        steps = GameCenterWriteStep.Kind.allCases.flatMap { kind in draft.steps.filter { $0.kind == kind } }
        skipped = draft.skipped
        ids = draft.ids
    }

    /// How many steps of `kind` there are.
    public func count(of kind: GameCenterWriteStep.Kind) -> Int {
        steps.count { $0.kind == kind }
    }
}

extension GameCenterPlan {
    /// The plan while the entries are gone through, its steps still in the entries' order.
    private struct Draft {
        var steps: [GameCenterWriteStep] = []
        var skipped: [String] = []
        var ids: GameCenterKnownIDs
        /// The leaderboards of the file that App Store Connect has or that a step creates.
        private var linkable: Set<String> = []

        init(ids: GameCenterKnownIDs) {
            self.ids = ids
        }

        mutating func add(_ entry: GameCenterEntryComparison) {
            let place = GameCenterPlace(kind: entry.kind, vendorIdentifier: entry.vendorIdentifier)
            guard entry.difference != .notCompared else {
                skipped.append("\(place): present in App Store Connect and not compared, skipped")
                return
            }
            guard let file = entry.file else {
                return
            }
            // A link goes to a leaderboard whatever state its version is in.
            if entry.kind == .leaderboard, let id = entry.stored?.id {
                ids.entries[place] = id
                linkable.insert(entry.vendorIdentifier)
            }
            // Its content is thrown away as a whole when the version turns out not to be editable.
            var draft = Self(ids: ids)
            draft.linkable = linkable
            if let stored = entry.stored {
                draft.addChanges(from: stored, to: file, place: place)
            } else if file.attributes["archived"] == .flag(true) {
                skipped.append("\(place): new and archived in the file, and armador archives nothing, skipped")
                return
            } else {
                draft.steps.append(.createEntry(place, file.writtenAttributes))
                if entry.kind == .leaderboard {
                    linkable.insert(entry.vendorIdentifier)
                }
            }
            for localization in entry.localizations {
                draft.add(localization, of: place)
            }
            draft.ids.pictures[place] = entry.stored?.picture?.id
            draft.addPicture(entry.picture, place: place)
            draft.addLinks(entry.links, place: place)
            guard !draft.steps.isEmpty || !draft.skipped.isEmpty else {
                return
            }
            guard entry.stored == nil || entry.version?.isEditable == true else {
                let state = entry.version.map { "version \($0.number) is \($0.state ?? "in no known state")" } ?? "it has no version"
                skipped.append("\(place): needs a new version, skipped (\(state))")
                return
            }
            steps += draft.steps
            skipped += draft.skipped
            ids = draft.ids
        }

        private mutating func addChanges(from stored: GameCenterEntry, to file: GameCenterEntry, place: GameCenterPlace) {
            ids.entries[place] = stored.id
            ids.versions[place] = stored.version?.id
            var changes = GameCenterComparison.differing(from: stored.attributes, to: file.attributes)
            if changes.removeValue(forKey: "archived") != nil {
                skipped.append("\(place): archived differs, and armador changes it in neither direction, skipped")
            }
            let writable = writable(changes, place: place)
            if !writable.isEmpty {
                steps.append(.updateEntry(place, writable))
            }
        }

        private mutating func add(_ localization: GameCenterLocalizationComparison, of entry: GameCenterPlace) {
            guard let file = localization.file else {
                return
            }
            let place = GameCenterPlace(kind: entry.kind, vendorIdentifier: entry.vendorIdentifier, locale: localization.locale)
            if let stored = localization.stored {
                ids.localizations[place] = stored.id
                ids.pictures[place] = stored.picture?.id
                let changes = writable(GameCenterComparison.differing(from: stored.attributes, to: file.attributes), place: place)
                if !changes.isEmpty {
                    steps.append(.updateLocalization(place, changes))
                }
            } else {
                steps.append(.createLocalization(place, file.writtenAttributes))
            }
            addPicture(localization.pictures, place: place)
        }

        /// One step links all the leaderboards an activity lacks: a request takes a list of them.
        private mutating func addLinks(_ links: [GameCenterLinkComparison], place: GameCenterPlace) {
            var missing: [String] = []
            for link in links {
                switch link.difference {
                case .new:
                    if let other = link.otherActivity {
                        skipped.append("\(place): leaderboard \(link.leaderboard) is linked to activity \(other) in App Store "
                            + "Connect, whose interface gives a leaderboard one activity, and armador takes no link away: "
                            + "remove it there and run this again, skipped")
                    } else if linkable.contains(link.leaderboard) {
                        missing.append(link.leaderboard)
                    } else {
                        skipped.append("\(place): leaderboard \(link.leaderboard) is not written, so it is not linked, skipped")
                    }
                case .notCompared:
                    skipped.append("\(place): App Store Connect gave only some of its links, and leaderboard "
                        + "\(link.leaderboard) is not among them, skipped")
                case .changed,
                     .unchanged,
                     .onlyRemote:
                    break
                }
            }
            if !missing.isEmpty {
                steps.append(.linkLeaderboards(place, missing))
            }
        }

        private mutating func addPicture(_ comparison: GameCenterPictureComparison, place: GameCenterPlace) {
            guard let path = comparison.file?.path, let size = comparison.file?.fileSize else {
                return
            }
            let picture = GameCenterPictureFile(path: path, size: size)
            switch comparison.difference {
            case .new:
                steps.append(.sendPicture(place, picture))
            case .changed:
                // Apple's page on uploading says a picture already sent is deleted before another is made, and
                // a waiting one was created for the old size, so the file's bytes cannot go to either.
                let stored = comparison.stored?.fileSize.map { "\($0) bytes, " } ?? ""
                skipped.append("\(place): its picture has another size (\(stored)the file's \(size)) and armador "
                    + "deletes nothing: delete it in App Store Connect and run this again, skipped")
            case .unchanged,
                 .notCompared:
                if comparison.problem == GameCenterPicture.waitingState {
                    steps.append(.resumePicture(place, picture))
                } else if comparison.problem == GameCenterPicture.failedState {
                    skipped.append("\(place): its picture is \(GameCenterPicture.failedState) and armador deletes nothing: "
                        + "delete it in App Store Connect and run this again, skipped")
                }
            case .onlyRemote,
                 nil:
                break
            }
        }

        /// The `changes` that set a value. The library's update requests leave out an attribute without one,
        /// so a value App Store Connect holds and the file has emptied cannot be cleared.
        private mutating func writable(_ changes: [String: GameCenterValue],
                                       place: GameCenterPlace) -> [String: GameCenterValue] {
            let emptied = changes.filter(\.value.isEmpty).keys.sorted()
            if !emptied.isEmpty {
                skipped.append("\(place): \(emptied.joined(separator: ", ")) is empty in the file, and armador cannot clear "
                    + "a value, skipped")
            }
            return changes.filter { !$0.value.isEmpty }
        }
    }
}
