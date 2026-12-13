//
//  FlakyTestReconciliationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("FlakyTestReconciliation")
struct FlakyTestReconciliationTests {
    private let cascade = XcresultFixtures.cascadeXcsiftName
    private let modeBar = XcresultFixtures.modeBarXcsiftName

    private func cases(_ json: String) throws -> XcresultTestCases {
        try #require(XcresultTestCases(testsJSON: Data(json.utf8)))
    }

    @Test("The UI lane's expected-failure test is dropped from xcsift's flaky list")
    func expectedFailureDropped() throws {
        // Given: xcsift's real flaky_tests for the 3D UI pass, and that pass's bundle.
        let bundle = try cases(XcresultFixtures.uiLaneExpectedFailure)

        // When: they are reconciled.
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: [cascade], bundle: bundle)

        // Then: nothing is reported flaky, and the dropped name is stated once as not flaky.
        #expect(flaky.reportedCount == 0)
        #expect(flaky.dropped == [cascade])
        #expect(flaky.lines == [
            "▶ not flaky: \(cascade) — xcsift listed it, the .xcresult records no failed attempt beside a passing one"
        ])
    }

    @Test("The iterated 3D UI bundle: the real flake is confirmed, the expected failure is dropped")
    func iteratedBundleSplit() throws {
        // Given: xcsift's real flaky_tests for a run that held both a real flake and an
        // expected-failure cascade, and that run's bundle.
        let bundle = try cases(XcresultFixtures.uiLaneIterations)

        // When: they are reconciled.
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: [cascade, modeBar], bundle: bundle)

        // Then: the mode bar's failed repetition confirms it; the cascade's expected failures do not.
        #expect(flaky.confirmed == [modeBar])
        #expect(flaky.dropped == [cascade])
        #expect(flaky.unconfirmed.isEmpty)
        #expect(flaky.lines.first == "⚠︎ flaky: \(modeBar) — failed, then passed (confirmed in the .xcresult)")
    }

    @Test("A real retry xcsift missed is added from the bundle")
    func bundleOnlyFlakeAdded() throws {
        // Given: a retry run whose rescued test xcsift did not list.
        let bundle = try cases(XcresultFixtures.retryRun)

        // When: an empty xcsift list is reconciled with it.
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: [], bundle: bundle)

        // Then: the rescued test is reported, in xcsift's spelling.
        #expect(flaky.confirmed == ["RetryProbeTests.ProbeTests testFlakyThenPasses"])
    }

    @Test("An unreadable bundle keeps xcsift's list, marked unconfirmed")
    func unreadableBundleKeepsList() {
        // Given/When: xcsift's list reconciled with no bundle.
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: [cascade], bundle: nil)

        // Then: the name stays, marked as xcsift's word only.
        #expect(!flaky.bundleRead)
        #expect(flaky.unconfirmed == [cascade])
        #expect(flaky.lines == ["⚠︎ flaky: \(cascade) (unconfirmed — xcsift only)"])
    }

    @Test("A name the bundle does not contain is kept as unconfirmed, and says it was not found")
    func unknownNameKept() throws {
        // Given: a readable bundle and an xcsift name for a test it does not hold.
        let bundle = try cases(XcresultFixtures.retryRun)

        // When: they are reconciled.
        let flaky = FlakyTestReconciliation(
            xcsiftFlakyTests: ["Mod.Suite testGone", "RetryProbeTests.ProbeTests testFlakyThenPasses"],
            bundle: bundle
        )

        // Then: the unknown name is kept, the known flake confirmed, and it is not added twice.
        #expect(flaky.unconfirmed == ["Mod.Suite testGone"])
        #expect(flaky.confirmed == ["RetryProbeTests.ProbeTests testFlakyThenPasses"])
        #expect(flaky.lines.contains("⚠︎ flaky: Mod.Suite testGone (unconfirmed — xcsift only, not found in the .xcresult)"))
    }

    @Test("xcsift spellings match: Module.Class method, the -[…] wrapper, and a module prefix that differs")
    func spellingsMatch() throws {
        // Given: the retry bundle and three spellings of its rescued test.
        let bundle = try cases(XcresultFixtures.retryRun)

        // When/Then: every spelling is confirmed.
        for name in [
            "RetryProbeTests.ProbeTests testFlakyThenPasses",
            "-[RetryProbeTests.ProbeTests testFlakyThenPasses]",
            "OtherModule.ProbeTests testFlakyThenPasses"
        ] {
            let flaky = FlakyTestReconciliation(xcsiftFlakyTests: [name], bundle: bundle)
            #expect(flaky.confirmed == [name], "\(name) should match the bundle's test")
        }
    }
}
