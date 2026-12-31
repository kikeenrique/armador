//
//  GameCenterRemoteState.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What App Store Connect holds of an app's Game Center resources, as far as a comparison needs it.
public struct GameCenterRemoteState: Equatable, Sendable {
    /// The state of an app without Game Center.
    public static let disabled = Self(isEnabled: false, entries: [])

    /// Whether the app has a Game Center record.
    public let isEnabled: Bool
    /// App Store Connect's id of that record.
    public let detailID: String?
    public let entries: [GameCenterEntry]
    /// The vendor identifiers that only the first version of Apple's interface lists, so whose attributes
    /// are not known.
    public let unreadIdentifiers: [GameCenterKind: Set<String>]
    /// What was not read, one line each.
    public let notes: [String]

    public init(isEnabled: Bool,
                detailID: String? = nil,
                entries: [GameCenterEntry],
                unreadIdentifiers: [GameCenterKind: Set<String>] = [:],
                notes: [String] = []) {
        self.isEnabled = isEnabled
        self.detailID = detailID
        self.entries = entries
        self.unreadIdentifiers = unreadIdentifiers
        self.notes = notes
    }

    /// Reads what comparing `bundle` needs. The localizations cost a request per entry, so they are read
    /// only for an entry the bundle holds too. Activities are not asked for when the bundle holds none.
    public static func read(from reader: some GameCenterRemoteReader, comparing bundle: GameCenterBundle) async throws -> Self {
        guard let detail = try await reader.detail() else {
            return .disabled
        }
        var entries: [GameCenterEntry] = []
        var unread: [GameCenterKind: Set<String>] = [:]
        for kind in GameCenterKind.allCases {
            let wanted = Set(bundle.entries.filter { $0.kind == kind }.map(\.vendorIdentifier))
            guard kind != .activity || !wanted.isEmpty else {
                continue
            }
            let remote = try await reader.entries(of: kind, detailID: detail.id)
            for entry in remote {
                guard let version = entry.version, wanted.contains(entry.vendorIdentifier) else {
                    entries.append(entry)
                    continue
                }
                let whole = try await entry.with(localizations: reader.localizations(of: kind, versionID: version.id))
                try await entries.append(kind == .activity
                    ? whole.with(picture: reader.defaultPicture(versionID: version.id))
                    : whole)
            }
            unread[kind] = detail.firstInterfaceIdentifiers[kind, default: []].subtracting(remote.map(\.vendorIdentifier))
        }
        let notes = detail.isInGroup
            ? ["the app is in a Game Center group; the group's own achievements and leaderboards are not read"]
            : []
        return Self(isEnabled: true, detailID: detail.id, entries: entries, unreadIdentifiers: unread, notes: notes)
    }
}
