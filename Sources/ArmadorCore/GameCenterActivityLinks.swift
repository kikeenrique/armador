//
//  GameCenterActivityLinks.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The leaderboards each activity of a `.gamekit` bundle is linked to, read from the list under ``key``: it
/// alternates a kind's word and an object of activity identifier to the identifiers of entries of that kind.
struct GameCenterActivityLinks {
    /// The key of the links under the file's `resources`.
    static let key = "gameActivityAssociatedResources"

    /// The word of the one kind armador links to an activity.
    private static let leaderboardWord = "Leaderboard"

    /// The vendor identifiers of the leaderboards by the activity's, sorted.
    private(set) var leaderboards: [String: [String]] = [:]
    /// What of the list is wrong, one line each.
    private(set) var problems: [String] = []

    /// Reads `value`, checked against the vendor identifiers the file holds.
    init(_ value: TuistJSONValue?, activities: Set<String>, leaderboards known: Set<String>) {
        guard let value, value != .null, value != .object([:]) else {
            return
        }
        guard case let .array(items) = value, items.count.isMultiple(of: 2) else {
            tellShape()
            return
        }
        for index in stride(from: 0, to: items.count, by: 2) {
            guard case let .string(word) = items[index], case let .object(links) = items[index + 1] else {
                tellShape()
                return
            }
            guard word == Self.leaderboardWord else {
                problems.append("\(Self.key): it links activities to \(word), and armador sends leaderboard links only")
                continue
            }
            for (activity, entries) in links.sorted(by: { $0.key < $1.key }) {
                add(entries, to: activity, activities: activities, known: known)
            }
        }
    }

    private mutating func tellShape() {
        problems.append("\(Self.key): a list that alternates a kind's word and an object of activity identifiers is expected")
    }

    private mutating func add(_ entries: TuistJSONValue, to activity: String, activities: Set<String>, known: Set<String>) {
        guard activities.contains(activity) else {
            problems.append("\(Self.key): no activity has the vendorIdentifier \(activity)")
            return
        }
        guard case let .array(items) = entries else {
            problems.append("\(Self.key) \(activity): a list of identifiers is expected")
            return
        }
        var identifiers = Set(leaderboards[activity] ?? [])
        for item in items {
            guard case let .string(identifier) = item else {
                problems.append("\(Self.key) \(activity): a list of identifiers is expected")
                return
            }
            if known.contains(identifier) {
                identifiers.insert(identifier)
            } else {
                problems.append("\(Self.key) \(activity): no leaderboard has the vendorIdentifier \(identifier)")
            }
        }
        leaderboards[activity] = identifiers.sorted()
    }
}
