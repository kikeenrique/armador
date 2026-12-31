//
//  GameCenterLinkComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One link of an activity to a leaderboard, compared.
public struct GameCenterLinkComparison: Equatable, Sendable {
    /// The leaderboard's vendor identifier.
    public let leaderboard: String
    /// How the link stands: new, unchanged, only in App Store Connect, or not compared.
    public let difference: GameCenterDifference
    /// The other activity App Store Connect links the leaderboard to. Its interface gives a leaderboard one
    /// activity, so a new link could take the leaderboard from that one.
    public let otherActivity: String?

    /// Compares the links of an activity the file holds, by leaderboard.
    ///
    /// - Parameters:
    ///   - file: The leaderboards the file links to the activity.
    ///   - stored: App Store Connect's activity; nil when it has none.
    ///   - others: The activity App Store Connect links each leaderboard to, for those of other activities.
    static func all(file: [String], stored: GameCenterEntry?, others: [String: String]) -> [Self] {
        let old = Set(stored?.links ?? [])
        return Set(file).union(old).sorted().map { leaderboard in
            let difference: GameCenterDifference = switch (file.contains(leaderboard), old.contains(leaderboard)) {
            case (true, true):
                .unchanged
            case (false, _):
                .onlyRemote
            case (true, false):
                stored?.hasUnreadLinks == true ? .notCompared : .new
            }
            return Self(leaderboard: leaderboard,
                        difference: difference,
                        otherActivity: difference == .new ? others[leaderboard] : nil)
        }
    }
}
