//
//  FlakyTestReconciliation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  xcsift's `flaky_tests` checked against the lane's `.xcresult` (TC-104). xcsift 1.5.0 reads an
//  `XCTExpectFailure` block's issue line as a failure followed by the pass, so a test with an expected
//  failure — TC-87's `testCascadeSelectionShowsDetail` — was listed as flaky on every run,
//  while its bundle recorded ONE attempt with the result `Expected Failure`. Not re-measured on 1.6.0:
//  no saved UITests log exists to run it over; the 1.5.1–1.6.0 parser changes are on the Swift Testing
//  path and this test is XCTest, so it is expected unchanged — an inference, not a measurement. The
//  bundle is the source of truth for attempts (``XcresultTestCase/isFlaky``), so:
//
//  - an xcsift name the bundle shows as flaky is **confirmed**;
//  - an xcsift name the bundle shows as NOT flaky (one attempt, or no failed attempt) is **dropped** —
//    it is still printed, once, as "not flaky", so the filter is never silent;
//  - an xcsift name the bundle does not contain, or every name when the bundle could not be read, is
//    kept as **unconfirmed — xcsift only**;
//  - a test the bundle shows as flaky that xcsift did NOT list is added to the confirmed list.
//
//  Pure. Matching is by ``XcresultTestCase/matchKeys`` (xcsift's `Target.Class method`, and softer
//  spellings for Swift Testing display names).
//

import Foundation

public struct FlakyTestReconciliation: Sendable, Equatable {
    /// The flaky tests the bundle confirms, xcsift's order first, then the ones only the bundle had.
    public let confirmed: [String]
    /// xcsift names the bundle shows ran once or never failed — not flaky (TC-104).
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
