//
//  TestRunGroupedWarningsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// A passed test's runtime warnings when Xcode's bundle groups them under a "Multiple Runtime Warnings"
/// node with no children: the texts read from the summary and the test's activities, or the honest
/// line and lower-bound count when no read lists them.
@Suite("armador test — runtime warnings the bundle groups without listing")
struct TestRunGroupedWarningsTests {
    /// A passed UI test whose warnings the bundle groups under a childless "Multiple Runtime Warnings"
    /// node, and one whose single warning is a node of its own: the shape a real bundle gives.
    private static let childlessGroupTree = #"""
    {"testNodes":[{"nodeType":"Test Plan","name":"UITests","children":[
      {"nodeType":"Test Case","name":"opensTheDoor()","nodeIdentifier":"DoorTests/opensTheDoor()",
       "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleUITests/DoorTests/opensTheDoor",
       "result":"Passed","children":[{"name":"Multiple Runtime Warnings","nodeType":"Runtime Warning"}]},
      {"nodeType":"Test Case","name":"showsHistory()","nodeIdentifier":"DoorTests/showsHistory()",
       "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleUITests/DoorTests/showsHistory",
       "result":"Passed","children":[{"name":"main thread text","nodeType":"Runtime Warning"}]}
    ]}]}
    """#

    /// The bundle summary's runtime warnings, which name no test.
    private static let summary = #"""
    {"result":"Passed","runtimeWarnings":[
      {"issueType":"Runtime Warning","message":"priority inversion text"},
      {"issueType":"Runtime Warning","message":"main thread text"},
      {"issueType":"Runtime Warning","message":"main thread text"}]}
    """#

    /// The grouped test's activities: each warning is an activity titled with its text, with no activity
    /// type, nested under an ordinary step.
    private static let activities = #"""
    {"testIdentifier":"DoorTests/opensTheDoor()","testRuns":[{"activities":[
      {"activityType":"com.apple.dt.xctest.activity-type.internal","title":"Set Up"},
      {"activityType":"com.apple.dt.xctest.activity-type.internal","title":"Tap \"door\" Button","childActivities":[
        {"activityType":"com.apple.dt.xctest.activity-type.internal","title":"Wait for com.example.app to idle",
         "childActivities":[{"isAssociatedWithFailure":false,"title":"main thread text"}]}]},
      {"activityType":"com.apple.dt.xctest.activity-type.internal","title":"Wait for com.example.app to idle",
       "childActivities":[{"isAssociatedWithFailure":false,"title":"priority inversion text"}]}]}]}
    """#

    @Test("a childless grouping node is not a warning text: the count is a lower bound and the line says so")
    func childlessGroupStaysHonest() throws {
        // Given: the real shape, with no other read of the bundle.
        let cases = try #require(XcresultTestCases(testsJSON: Data(Self.childlessGroupTree.utf8)))

        // When: the console lines are built.
        let lines = TestRunConsoleLines(results: TestRunResults(bundle: cases, report: nil, repositoryRoot: "/repo"))
            .passedTestWarningLines

        // Then: the group is one line that says the bundle does not list it, counted as at least two.
        #expect(cases.unlistedRuntimeWarningTests == ["DoorTests/opensTheDoor()"])
        #expect(lines == [
            "⚠︎ 2 passed tests recorded at least 3 warnings (a warning does not fail a test):",
            "  ⚠︎ ExampleUITests.DoorTests opensTheDoor — several runtime warnings (the result bundle does not list them here)",
            "  ⚠︎ ExampleUITests.DoorTests showsHistory — main thread text"
        ])
    }

    @Test("a childless group is listed from the test's activities that match the bundle's runtime warnings")
    func childlessGroupListedFromActivities() throws {
        // Given: the real shape, the summary and the grouped test's activities.
        let cases = try #require(XcresultTestCases(testsJSON: Data(Self.childlessGroupTree.utf8)))

        // When: the group's texts are read and put in its place.
        let messages = XcresultRuntimeWarningTexts.bundleMessages(summaryJSON: Data(Self.summary.utf8))
        let texts = XcresultRuntimeWarningTexts.testMessages(activitiesJSON: Data(Self.activities.utf8),
                                                             bundleMessages: messages)
        let listed = cases.listingRuntimeWarnings(["DoorTests/opensTheDoor()": texts])
        let lines = TestRunConsoleLines(results: TestRunResults(bundle: listed, report: nil, repositoryRoot: "/repo"))
            .passedTestWarningLines

        // Then: the two texts, in the order the test met them, and an exact count.
        #expect(texts == ["main thread text", "priority inversion text"])
        #expect(listed.unlistedRuntimeWarningTests.isEmpty)
        #expect(lines == [
            "⚠︎ 2 passed tests recorded 3 warnings (a warning does not fail a test):",
            "  ⚠︎ ExampleUITests.DoorTests opensTheDoor — main thread text",
            "  ⚠︎ ExampleUITests.DoorTests opensTheDoor — priority inversion text",
            "  ⚠︎ ExampleUITests.DoorTests showsHistory — main thread text"
        ])
    }

    @Test("a read that finds nothing, or a document of another shape, leaves the group unlisted")
    func emptyReadsKeepTheGroup() throws {
        // Given: the real shape.
        let cases = try #require(XcresultTestCases(testsJSON: Data(Self.childlessGroupTree.utf8)))

        // When: the summary is unreadable, or the activities hold no warning text.
        let noMessages = XcresultRuntimeWarningTexts.bundleMessages(summaryJSON: Data("[]".utf8))
        let noTexts = XcresultRuntimeWarningTexts.testMessages(activitiesJSON: Data(Self.activities.utf8),
                                                               bundleMessages: noMessages)

        // Then: nothing is found and the cases stay as they were.
        #expect(noMessages.isEmpty)
        #expect(noTexts.isEmpty)
        #expect(cases.listingRuntimeWarnings(["DoorTests/opensTheDoor()": noTexts]) == cases)
    }
}
