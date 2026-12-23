//
//  XcresultTestSpanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcresultTestSpan")
struct XcresultTestSpanTests {
    private static let bundle = URL(fileURLWithPath: "/repo/build/TestResults-Unit.xcresult")
    private static let products = URL(fileURLWithPath: "/repo/build/Unit.xctestproducts")

    /// The top level of `xcrun xcresulttool get log --type action` on this repo's
    /// `TestResults-Unit-macOS.xcresult` (the pinned Xcode), with every nested `subsections`/`messages`
    /// array emptied — the real document is several MB. The three sections, their
    /// types, titles, start times and durations are verbatim.
    private let actionLog = """
    {
      "attachments" : [],
      "domainType" : "com.apple.dt.unit.cocoaUnitTest",
      "duration" : 80.72590100765228,
      "messages" : [],
      "result" : "succeeded",
      "startTime" : 1790460220.545,
      "subsections" : [
        {
          "attachments" : [],
          "domainType" : "Xcode.IDEActivityLogDomainType.LaunchLog",
          "duration" : 80.58814203739166,
          "messages" : [],
          "result" : "succeeded",
          "startTime" : 1790460220.683,
          "subsections" : [],
          "title" : "Launch actions"
        },
        {
          "attachments" : [],
          "domainType" : "Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup",
          "duration" : 39.44799101352692,
          "messages" : [],
          "result" : "succeeded",
          "startTime" : 1790460261.178,
          "subsections" : [],
          "title" : "Testing Configuration 1"
        },
        {
          "attachments" : [],
          "domainType" : "com.apple.dt.IDE.UnitTestLogSection.Coverage",
          "duration" : 0,
          "messages" : [],
          "result" : "succeeded",
          "startTime" : 1790460300.81,
          "subsections" : [],
          "title" : "Generating coverage report"
        }
      ],
      "title" : "Test ExampleApp-Tests"
    }
    """

    @Test("The testing section's duration is the span — not the whole action, not the launch log")
    func readsTestingSection() throws {
        // Given: a real action log's top level (build inside "Launch actions", tests in the configuration).
        let data = Data(actionLog.utf8)

        // When: the span is read.
        let seconds = try #require(XcresultTestSpan.seconds(fromActionLogJSON: data))

        // Then: it is the configuration group's 39.4 s, not the action's 80.7 s.
        #expect(abs(seconds - 39.44799101352692) < 1e-6)
    }

    @Test("Several test-plan configurations sum")
    func sumsConfigurations() {
        // Given: two testing sections, one per configuration.
        let json = """
        {"subsections": [
          {"domainType": "Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup", "duration": 10.5},
          {"domainType": "Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup", "duration": 2}
        ]}
        """

        // When/Then: the span is their total.
        #expect(XcresultTestSpan.seconds(fromActionLogJSON: Data(json.utf8)) == 12.5)
    }

    @Test("A log with no testing section, or not a log at all, reads as nil", arguments: [
        #"{"subsections": [{"domainType": "Xcode.IDEActivityLogDomainType.LaunchLog", "duration": 40}]}"#,
        #"{"duration": 80}"#,
        "Error: the bundle could not be opened",
        ""
    ])
    func unreadableIsNil(json: String) {
        // Given/When: a build that never reached a test, a document of another shape, or no JSON.
        let seconds = XcresultTestSpan.seconds(fromActionLogJSON: Data(json.utf8))

        // Then: no span is invented.
        #expect(seconds == nil)
    }

    @Test("A run that tests asks for the bundle's action log",
          arguments: [TestBuildMode.buildAndTest, .testWithoutBuilding(products: products)])
    func xcrunArguments(mode: TestBuildMode) {
        // Given/When/Then: `xcresulttool get log --type action` on the given bundle.
        #expect(XcresultTestSpan.xcrunArguments(bundle: Self.bundle, mode: mode) == [
            "xcresulttool", "get", "log", "--type", "action", "--path", "/repo/build/TestResults-Unit.xcresult"
        ])
    }

    @Test("A build for testing, which executes no test, asks for no action log")
    func buildForTestingAsksForNoLog() {
        // Given: the mode whose bundle holds no action log.
        let mode = TestBuildMode.buildForTesting(products: Self.products)

        // When/Then: there is no command to run.
        #expect(XcresultTestSpan.xcrunArguments(bundle: Self.bundle, mode: mode).isEmpty)
    }
}
