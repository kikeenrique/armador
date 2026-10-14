//
//  XcsiftTestReportTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

/// The fixtures are the SHAPES xcsift 1.5.0 printed over this repo's saved logs on 2026-09-25 (a
/// retry-rescued probe log, a failed macOS UITest log, a clone-parallel log with no `test_time`),
/// re-checked on 1.6.0 — the rescued, clone-parallel and build-error shapes came out identical.
@Suite("XcsiftTestReport")
struct XcsiftTestReportTests {
    private let rescuedRun = """
    {
      "slow_tests" : [
        { "test" : "Mod.Suite testY", "duration" : 90 },
        { "duration" : 2, "test" : "Mod.Suite testX" }
      ],
      "summary" : {
        "passed_tests" : 2, "errors" : 0, "warnings" : 0, "flaky_tests" : 1,
        "slow_tests" : 2, "failed_tests" : 1, "linker_errors" : 0, "test_time" : "92.500s"
      },
      "failed_tests" : [
        { "line" : 12, "message" : "XCTAssertTrue failed", "file" : "/repo/Suite.swift",
          "duration" : 1.5, "test" : "Mod.Suite testX" }
      ],
      "status" : "failed",
      "flaky_tests" : [ "Mod.Suite testX" ]
    }
    """

    @Test("A full document decodes its counts, test time, failures, flaky and slow tests")
    func decodesFullDocument() throws {
        // Given: the document xcsift prints for a run whose one failure was rescued by a retry.
        // When: it is parsed.
        let report = try #require(XcsiftTestReport.parse(rescuedRun))

        // Then: every field the summary reads is there, with the durations as numbers.
        #expect(report.passedCount == 2)
        #expect(report.failedCount == 1)
        #expect(report.testTime == 92.5)
        #expect(report.failedTests == [XcsiftTestReport.FailedTest(test: "Mod.Suite testX",
                                                                   message: "XCTAssertTrue failed",
                                                                   file: "/repo/Suite.swift",
                                                                   line: 12,
                                                                   duration: 1.5)])
        #expect(report.flakyTests == ["Mod.Suite testX"])
        #expect(report.slowTests.map(\.duration) == [90, 2])
    }

    @Test("The GitHub workflow commands xcsift appends under GITHUB_ACTIONS do not break the parse")
    func dropsWorkflowCommands() {
        // Given: the same document followed by the `::error` / `::notice` lines xcsift appends on GitHub.
        let output = rescuedRun + """

        ::error file=/repo/Suite.swift,line=12,title=Mod.Suite testX::XCTAssertTrue failed
        ::notice ::Build failed, 1 failed test, 2 passed tests, 2 slow tests, 1 flaky test
        """

        // When: it is parsed.
        let report = XcsiftTestReport.parse(output)

        // Then: the document is still read.
        #expect(report?.passedCount == 2, "the appended annotations must be dropped before decoding")
    }

    @Test("A document with no test_time and no lists decodes with those fields empty")
    func decodesSparseDocument() throws {
        // Given: the shape of a clone-parallel lane, which carries no `test_time` and no lists.
        let output = """
        { "summary" : { "failed_tests" : 0, "passed_tests" : 1696, "errors" : 0 }, "status" : "success" }
        """

        // When: it is parsed.
        let report = try #require(XcsiftTestReport.parse(output))

        // Then: the counts are read and the missing fields are nil or empty rather than an error.
        #expect(report.passedCount == 1696)
        #expect(report.testTime == nil)
        #expect(report.failedTests.isEmpty && report.flakyTests.isEmpty && report.slowTests.isEmpty)
        #expect(report.buildErrors.isEmpty)
    }

    @Test("A compile failure's errors decode with file and line, and a tool error with neither a path nor a line")
    func decodesBuildErrors() throws {
        // Given: xcsift 1.5.0's `-f json` output, observed 2026-09-26 and re-checked on 1.6.0, over a raw
        // xcodebuild excerpt with one `file.swift:10:5: error:` line and `** TEST FAILED **`, plus a tool
        // error with no source location.
        let output = """
        {
          "status" : "failed",
          "summary" : { "failed_tests" : 0, "linker_errors" : 0, "warnings" : 1, "errors" : 2 },
          "errors" : [
            { "file" : "/repo/Projects/SampleCoreKit/Sources/Widget.swift",
              "message" : "cannot find 'undefinedThing' in scope", "line" : 10 },
            { "file" : "xcodebuild", "message" : "Unable to find a device matching the provided destination specifier:" }
          ]
        }
        """

        // When: it is parsed.
        let report = try #require(XcsiftTestReport.parse(output))

        // Then: both errors are read in order, the tool error with no line; no test ran.
        #expect(report.buildErrors == [
            .init(message: "cannot find 'undefinedThing' in scope",
                  file: "/repo/Projects/SampleCoreKit/Sources/Widget.swift",
                  line: 10),
            .init(message: "Unable to find a device matching the provided destination specifier:", file: "xcodebuild")
        ])
        #expect(report.passedCount == 0 && report.failedTests.isEmpty)
    }

    @Test("xcsift's usage error on an empty log is not a document")
    func rejectsNonDocument() {
        // Given / When: the text xcsift prints when its stdin was empty.
        let report = XcsiftTestReport.parse("Error: No input provided. Please pipe xcodebuild output to xcsift.\n")

        // Then: there is no report, so the summary says none could be read.
        #expect(report == nil)
    }
}
