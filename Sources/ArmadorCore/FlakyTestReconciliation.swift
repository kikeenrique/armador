//
//  FlakyTestReconciliation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// xcsift's `flaky_tests` checked against the lane's `.xcresult`, which is the source of truth for
/// attempts (``XcresultTestCase/isFlaky``).
///
/// xcsift parses its list from the log text, so it can name a test the bundle records as one attempt,
/// or miss one the bundle records as retried. A name the bundle
/// confirms is kept, one it contradicts is dropped but still printed once as "not flaky", one it cannot
/// check is kept as unconfirmed, and a flaky test only the bundle has is added. Names match by
/// ``XcresultTestCase/matchKeys``.
public struct FlakyTestReconciliation: Sendable, Equatable {
    /// The flaky tests the bundle confirms, xcsift's order first, then the ones only the bundle had.
    public let confirmed: [String]
    /// xcsift names the bundle shows ran once or never failed — not flaky.
    public let dropped: [String]
    /// xcsift names the bundle could not confirm — unreadable bundle, or a name it does not contain.
    public let unconfirmed: [String]
    /// Whether a bundle was read at all.
    public let bundleRead: Bool

    /// The flaky tests to report: the confirmed ones and the unconfirmed ones.
    public var reportedCount: Int {
        confirmed.count + unconfirmed.count
    }

    /// The lines printed after the run — none when there is nothing to say.
    public var lines: [String] {
        confirmed.map { "⚠︎ flaky: \($0) — failed, then passed (confirmed in the .xcresult)" }
            + unconfirmed.map { "⚠︎ flaky: \($0) (\(Self.unconfirmedNote(bundleRead: bundleRead)))" }
            + dropped.map {
                "▶ not flaky: \($0) — xcsift listed it, the .xcresult records no failed attempt beside a passing one"
            }
    }

    /// - Parameters:
    ///   - xcsiftFlakyTests: xcsift's `flaky_tests`.
    ///   - bundle: the lane's test cases, or `nil` when the `.xcresult` could not be read.
    public init(xcsiftFlakyTests: [String], bundle: XcresultTestCases?) {
        guard let bundle else {
            confirmed = []
            dropped = []
            unconfirmed = xcsiftFlakyTests
            bundleRead = false
            return
        }
        var confirmed: [String] = []
        var dropped: [String] = []
        var unconfirmed: [String] = []
        var matchedFlaky: Set<String> = []
        for name in xcsiftFlakyTests {
            let keys = Self.lookupKeys(forXcsiftName: name)
            let matches = bundle.all.filter { !$0.matchKeys.isDisjoint(with: keys) }
            if matches.isEmpty {
                unconfirmed.append(name)
            } else if let flaky = matches.first(where: \.isFlaky) {
                confirmed.append(name)
                matchedFlaky.insert(flaky.identifierURL)
            } else {
                dropped.append(name)
            }
        }
        let bundleOnly = bundle.all
            .filter { $0.isFlaky && !matchedFlaky.contains($0.identifierURL) }
            .map(\.displayName)
            .filter { !confirmed.contains($0) }
        self.confirmed = confirmed + bundleOnly
        self.dropped = dropped
        self.unconfirmed = unconfirmed
        bundleRead = true
    }

    /// Why an unconfirmed name is kept.
    static func unconfirmedNote(bundleRead: Bool) -> String {
        bundleRead ? "unconfirmed — xcsift only, not found in the .xcresult" : "unconfirmed — xcsift only"
    }

    /// The spellings of an xcsift name to look up: as given, without an `-[…]` wrapper, and as
    /// `Class method` (the module prefix dropped) for a target whose module name differs.
    static func lookupKeys(forXcsiftName name: String) -> Set<String> {
        var bare = name.trimmingCharacters(in: .whitespaces)
        if bare.hasPrefix("-["), bare.hasSuffix("]") {
            bare = String(bare.dropFirst(2).dropLast())
        }
        var keys: Set<String> = [bare]
        if let space = bare.firstIndex(of: " ") {
            let owner = bare[..<space]
            let method = bare[bare.index(after: space)...]
            let type = owner.split(separator: ".").last.map(String.init) ?? String(owner)
            keys.insert("\(type) \(method)")
        }
        return keys
    }
}
