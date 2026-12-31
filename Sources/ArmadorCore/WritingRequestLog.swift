//
//  WritingRequestLog.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Counts the requests of `armador game-center --apply` by method and kind of resource, and lets through only
/// the ones it is made of: no DELETE, and no write to anything but the resources it writes.
///
/// ``ReadOnlyRequestLog`` is what a command that only reads uses.
public actor WritingRequestLog {
    /// The kinds of resource each writing method may be sent to. A submission for review and a release are
    /// kinds of their own, so neither can be created or changed.
    private static let writable: [String: Set<String>] = [
        "POST": [
            "gameCenterDetails",
            "gameCenterAchievements", "gameCenterAchievementLocalizations", "gameCenterAchievementImages",
            "gameCenterLeaderboards", "gameCenterLeaderboardLocalizations", "gameCenterLeaderboardImages",
            "gameCenterActivities", "gameCenterActivityVersions", "gameCenterActivityLocalizations", "gameCenterActivityImages"
        ],
        "PATCH": [
            "gameCenterAchievements", "gameCenterAchievementLocalizations", "gameCenterAchievementImages",
            "gameCenterLeaderboards", "gameCenterLeaderboardLocalizations", "gameCenterLeaderboardImages",
            "gameCenterActivities", "gameCenterActivityLocalizations", "gameCenterActivityImages"
        ]
    ]

    /// How many requests to App Store Connect were let through, by `<method> <kind of resource>`.
    public private(set) var counts: [String: Int] = [:]
    /// How many requests sent a picture's bytes to a host App Store Connect named; they are no requests of
    /// its interface.
    public private(set) var uploads = 0
    /// The HTTP status of the last answer.
    public private(set) var lastStatus: Int?

    public init() {
        // Starts empty.
    }

    /// Counts a request about to be sent to App Store Connect at `path`; throws a ``RefusedRequestError``
    /// for one the command has no use for.
    public func admit(method: String?, path: String?) throws {
        // `/v2/<kind>` or `/v2/<kind>/<id>/<related>`: the kind follows the version.
        let parts = (path ?? "").split(separator: "/").map(String.init)
        let kind = parts.count > 1 ? parts[1] : "none"
        let method = method ?? "none"
        // A write goes to a resource or to one of its kind, and to one relationship alone: a POST adds the links
        // of an activity to leaderboards, where a DELETE would take links away.
        let isLink = method == "POST" && kind == "gameCenterActivities" && parts.count == 5
            && parts[3...] == ["relationships", "leaderboardsV2"]
        guard method == "GET" || isLink || (parts.count <= 3 && Self.writable[method, default: []].contains(kind)) else {
            throw RefusedRequestError(method: method, target: path ?? "no path")
        }
        counts["\(method) \(kind)" + (isLink ? "/leaderboardsV2" : ""), default: 0] += 1
        lastStatus = nil
    }

    /// Counts a request about to send a picture's bytes; throws a ``RefusedRequestError`` for any method but
    /// PUT and for an address that is not encrypted.
    public func admitUpload(method: String?, scheme: String?) throws {
        guard method == "PUT", scheme == "https" else {
            throw RefusedRequestError(method: method ?? "none", target: "\(scheme ?? "no")-scheme upload host")
        }
        uploads += 1
        lastStatus = nil
    }

    /// Records the status of the answer to the last request.
    public func answered(status: Int?) {
        lastStatus = status
    }
}
