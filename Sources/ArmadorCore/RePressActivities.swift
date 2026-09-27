//
//  RePressActivities.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The TC-89 re-press count, read from one test's activities in the lane's `.xcresult`. On iOS the 3D
//  mode switch's `XCUIElement.selectSegment()` re-presses a segment whose held press did not commit and
//  records each extra press as a named activity, `TC-89: held press N of 3 on segment '…' did not
//  commit — …` (`Projects/FeatureSample3D/UITests/XCUIElement+SelectSegment.swift`). A
//  re-press rescues the test inside ONE attempt, so neither xcsift nor the retry count sees it; this
//  read is what keeps it visible (``RePressScan``). Pure; the per-test `xcresulttool` calls live in the
//  executable (`RePressScanPass`).
//
//  Where the activity lives, measured with the pinned Xcode on 2026-09-27: NOT in `get log --type
//  action` (a unit test's user activities are absent from it; a UI test's appear only inside the
//  emitted console text), but in `xcresulttool get test-results activities --test-id <id>`, whose
//  document is `testRuns[]` (one per attempt) → `activities[]` → nested `childActivities[]`, each with a
//  `title` and an `activityType` (`com.apple.dt.xctest.activity-type.userCreated` for
//  `XCTContext.runActivity`). The re-press has never fired in a real lane, so the shape was captured
//  from a scratch XCTest package that records the same title through the same API.
//

import Foundation

public enum RePressActivities {
    /// Every re-press activity's title starts with this.
    public static let titlePrefix = "TC-89: held press"

    /// `xcrun` arguments that print one test's activity trees (every attempt) as compact JSON.
    public static func xcrunArguments(bundle: URL, testIdentifierURL: String) -> [String] {
        [
            "xcresulttool",
            "get",
            "test-results",
            "activities",
            "--compact",
            "--path",
            bundle.path,
            "--test-id",
            testIdentifierURL
        ]
    }

    /// How many re-press activities the document records across all of the test's attempts, or `nil`
    /// when it is not an activities document.
    public static func count(fromActivitiesJSON data: Data) -> Int? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let runs = root["testRuns"] as? [[String: Any]] else {
            return nil
        }
        return runs.reduce(0) { total, run in
            total + count(in: run["activities"] as? [[String: Any]] ?? [])
        }
    }

    static func count(in activities: [[String: Any]]) -> Int {
        activities.reduce(0) { total, activity in
            let own = (activity["title"] as? String)?.hasPrefix(titlePrefix) == true ? 1 : 0
            return total + own + count(in: activity["childActivities"] as? [[String: Any]] ?? [])
        }
    }
}
