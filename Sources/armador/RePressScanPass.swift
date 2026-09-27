//
//  RePressScanPass.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test`'s scan of the lane's UI tests for TC-89 re-press activities: one
//  `xcresulttool get test-results activities` call per UI test, counted by
//  ``RePressActivities/count(fromActivitiesJSON:)``. Unit tests are never read (they cannot re-press),
//  so a unit lane spawns nothing.
//
//  Best-effort and bounded: each call has its own timeout, the whole scan a budget, and a test whose
//  read fails is skipped — the scan reports how many UI tests it read (``RePressScan``), so a short
//  scan says so instead of reading as "none". It never throws and cannot change a lane's exit code.
//

import ArmadorCore
import Foundation
import ReleaseCore

enum RePressScanPass {
    /// One test's read. Measured at ~0.04 s on the 3D UI bundle.
    static let perTestTimeoutSeconds: TimeInterval = 5
    /// The whole scan — the largest UI pass holds a few dozen tests, a second or two at the measured rate.
    static let budgetSeconds: TimeInterval = 20

    static func scan(bundle: URL, testCases: XcresultTestCases?) -> RePressScan {
        let uiTests = (testCases?.all ?? []).filter { $0.isUITest && !$0.identifierURL.isEmpty }
        guard !uiTests.isEmpty else {
            return .none
        }
        #if canImport(Darwin)
            let deadline = Date().addingTimeInterval(budgetSeconds)
            var scanned = 0
            var rePressed: [RePressedTest] = []
            for test in uiTests {
                guard Date() < deadline else {
                    break
                }
                guard let json = try? Shell.run("xcrun",
                                                RePressActivities.xcrunArguments(bundle: bundle,
                                                                                 testIdentifierURL: test.identifierURL),
                                                echo: false,
                                                stream: false,
                                                mergeStandardError: false,
                                                timeout: perTestTimeoutSeconds),
                    let count = RePressActivities.count(fromActivitiesJSON: Data(json.utf8)) else {
                    continue
                }
                scanned += 1
                if count > 0 {
                    rePressed.append(RePressedTest(test: test.displayName, extraPresses: count))
                }
            }
            return RePressScan(uiTestCount: uiTests.count, scannedCount: scanned, rePressed: rePressed)
        #else
            return RePressScan(uiTestCount: uiTests.count, scannedCount: 0, rePressed: [])
        #endif
    }
}
