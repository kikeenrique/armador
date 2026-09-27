//
//  RePressActivitiesTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("RePressActivities")
struct RePressActivitiesTests {
    @Test("Re-press activities are counted across attempts and nested children")
    func countsRePresses() {
        // Given: an activities document with one top-level and one nested TC-89 activity.
        let data = Data(XcresultFixtures.rePressActivities.utf8)

        // When / Then: both are counted.
        #expect(RePressActivities.count(fromActivitiesJSON: data) == 2)
    }

    @Test("A real UI test's ordinary activities count zero re-presses")
    func ordinaryActivitiesCountZero() {
        // Given / When / Then: the 3D mode-bar test's XCTest-internal activities hold no TC-89 title.
        #expect(RePressActivities.count(fromActivitiesJSON: Data(XcresultFixtures.ordinaryUIActivities.utf8)) == 0)
    }

    @Test("The prefix matches the title the UI helper records")
    func prefixMatchesHelperTitle() {
        // Given: the title `XCUIElement.selectSegment()` builds for a first extra press.
        let title = "TC-89: held press 1 of 3 on segment 'mode_byLocation' did not commit — "
            + "the synthesized touch was not delivered as a hold"

        // When / Then: the reader's prefix starts it.
        #expect(title.hasPrefix(RePressActivities.titlePrefix))
    }

    @Test("Not an activities document reads as nil", arguments: [#"{"testNodes": []}"#, "Error: no such test", ""])
    func unreadableIsNil(json: String) {
        // Given / When / Then: nothing is invented.
        #expect(RePressActivities.count(fromActivitiesJSON: Data(json.utf8)) == nil)
    }

    @Test("The xcrun arguments ask for one test's activities as compact JSON")
    func xcrunArguments() {
        // Given / When / Then: `xcresulttool get test-results activities --compact --test-id <url>`.
        let bundle = URL(fileURLWithPath: "/repo/build/TestResults-UITests.xcresult")
        #expect(RePressActivities.xcrunArguments(bundle: bundle, testIdentifierURL: "test://x/P/T/C/m") == [
            "xcresulttool", "get", "test-results", "activities", "--compact",
            "--path", "/repo/build/TestResults-UITests.xcresult", "--test-id", "test://x/P/T/C/m"
        ])
    }
}
