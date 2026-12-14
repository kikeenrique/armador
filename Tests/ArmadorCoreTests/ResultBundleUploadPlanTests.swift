//
//  ResultBundleUploadPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("ResultBundleUploadPlan")
struct ResultBundleUploadPlanTests {
    private let gitHub = ["GITHUB_RUN_NUMBER": "42", "GITHUB_RUN_ATTEMPT": "2"]

    /// This run's archive directory on GitHub, under the archive root `ResultsArchivePlan` writes.
    private var runArchive: String {
        ResultBundleUploadPlan.archiveRootShape + "/42-2/"
    }

    /// A typical red (87 MB), a runaway macOS UI bundle (6.5 GB) and a leg fail-fast skipped.
    private var mixed: [ResultBundleUploadPlan.Entry] {
        [
            .init(path: "build/TestResults-Snapshot-macOS.xcresult", bytes: 87_300_000),
            .init(path: "build/TestResults-UITests-macOS.xcresult", bytes: 6_500_000_000),
            .init(path: "build/TestResults-Unit-visionOS.xcresult", bytes: nil)
        ]
    }

    @Test("the limit is 200 MB, decimal")
    func limit() {
        // Given/When/Then: the one constant every upload step shares.
        #expect(ResultBundleUploadPlan.limitBytes == 200_000_000)
    }

    @Test("the archive root is the one `ResultsArchivePlan` writes, under the home directory")
    func archiveRoot() {
        // Given/When/Then: the shape names the same root as the results archive.
        #expect(ResultBundleUploadPlan.archiveRootShape == "~/" + ResultsArchivePlan.relativeRoot)
    }

    @Test("only produced bundles within the limit are uploaded, in the listed order")
    func uploadsWithinLimit() {
        // Given: a bundle at exactly the limit, one a byte over, one small and one absent.
        let plan = ResultBundleUploadPlan(entries: [
            .init(path: "build/A.xcresult", bytes: 200_000_000),
            .init(path: "build/B.xcresult", bytes: 200_000_001),
            .init(path: "build/C.xcresult", bytes: 1),
            .init(path: "build/D.xcresult", bytes: nil)
        ], environment: gitHub)
        // When/Then: the limit is inclusive; the absent bundle is neither uploaded nor withheld.
        #expect(plan.uploads.map(\.path) == ["build/A.xcresult", "build/C.xcresult"])
        #expect(plan.withheld.map(\.path) == ["build/B.xcresult"])
    }

    @Test("the step output lists the upload paths as one multi-line value")
    func githubOutput() {
        // Given: the mixed set. When: the GITHUB_OUTPUT block is rendered.
        let output = ResultBundleUploadPlan(entries: mixed, environment: gitHub).githubOutput(delimiter: "EOF")
        // Then: only the small bundle's path sits between the delimiters.
        #expect(output == "paths<<EOF\nbuild/TestResults-Snapshot-macOS.xcresult\nEOF\n")
    }

    @Test("nothing to upload yields an empty value, so the upload step's if: skips it")
    func emptyOutput() {
        // Given: only an oversized bundle. When: rendered. Then: the value is empty.
        let plan = ResultBundleUploadPlan(entries: [.init(path: "build/X.xcresult", bytes: 526_000_000)],
                                          environment: gitHub)
        #expect(plan.githubOutput(delimiter: "EOF") == "paths<<EOF\nEOF\n")
    }

    @Test("a withheld bundle's log line names the size, the limit and its place in the runner's archive")
    func withheldLogLine() {
        // Given: the mixed set on run 42, attempt 2. When: the log lines are rendered.
        let lines = ResultBundleUploadPlan(entries: mixed, environment: gitHub).logLines
        // Then: one line per bundle, the oversized one pointing at this run's archive directory.
        #expect(lines == [
            "▶ result bundle: build/TestResults-Snapshot-macOS.xcresult — 87.3 MB, passed to the upload (limit 200.0 MB)",
            "⚠︎ result bundle: build/TestResults-UITests-macOS.xcresult — 6500.0 MB, over the 200.0 MB limit, "
                + "NOT uploaded; it stays in the runner's results archive "
                + runArchive + "TestResults-UITests-macOS.xcresult",
            "▶ result bundle: build/TestResults-Unit-visionOS.xcresult — not produced by this run"
        ])
    }

    @Test("off GitHub the archive directory stays a placeholder shape")
    func archiveShapeOffGitHub() {
        // Given/When: no run variables. Then: the run directory is the placeholder, never a timestamp.
        let plan = ResultBundleUploadPlan(entries: mixed, environment: [:])
        #expect(plan.archiveDirectory == ResultBundleUploadPlan.archiveRootShape + "/<run number>-<attempt>/")
    }

    @Test("the step summary has one row per bundle and names the archive for the withheld one")
    func stepSummary() {
        // Given: the mixed set. When: the step summary is rendered.
        let summary = ResultBundleUploadPlan(entries: mixed, environment: gitHub).stepSummary
        // Then: each bundle has its row and the withheld row carries the archive path.
        #expect(summary.contains("| `TestResults-Snapshot-macOS.xcresult` | 87.3 MB | yes |"))
        let withheldRow = "| `TestResults-UITests-macOS.xcresult` | 6500.0 MB | **no**: over the limit; "
            + "in the runner's archive, `\(runArchive)TestResults-UITests-macOS.xcresult` |"
        #expect(summary.contains(withheldRow))
        #expect(summary.contains("| `TestResults-Unit-visionOS.xcresult` | — | not produced by this run |"))
    }
}
