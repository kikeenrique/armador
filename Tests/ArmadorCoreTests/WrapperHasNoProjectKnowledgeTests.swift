//
//  WrapperHasNoProjectKnowledgeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A source-level tripwire for the owner's rule (2026-09-10): **armador is a pure wrapper over
//  xcodebuild and carries no project knowledge — no test-suite names, no skip lists.** Nothing is held
//  back on any run: there is no list of suites to hold back, here or in the Tuist manifest. A run that
//  wants one suite says so with the plain `-only-testing:` xcodebuild already takes.
//
//  This is the regression a behavioural test cannot see. Two shapes were tried and rejected the same
//  day: `ArmadorCore/RecorderSuiteRegistry`, which listed six suites and derived both the
//  `-only-testing:` selectors and every ordinary run's `-skip-testing:` list from them; and a
//  `skippedTests:` list generated into five scheme test actions from a `Module.liveTestSuites` table.
//  Every assertion around either was green, because what was wrong with them was WHERE the knowledge
//  lived. So this test reads armador's own sources through `#filePath` — the same climb
//  `RetiredEnvironmentKnobTests` uses — and pins the absence. It reads the MANIFEST tier the same way
//  (`Tuist/ProjectDescriptionHelpers`, `Project.swift`, `Tuist.swift`), because the second rejected
//  design lived there and scanning only armador's sources pinned nothing about it (review 9.4).
//
//  `--record-replays` is not on the list below, and is not a counter-example: it takes one of Replay's
//  own record MODES, names no suite, and scopes nothing (``ReplayRecordMode``).
//

import Foundation
import Testing

@Suite("armador carries no project knowledge")
struct WrapperHasNoProjectKnowledgeTests {
    /// Names of this repository's live-network test suites, of the two recorder suites deleted on
    /// 2026-09-10, of the rejected registry, and of the retired flag that used to select a suite by
    /// name. Not one may appear in armador's sources — not as an argument, not as an example in a
    /// comment: the wrapper must stay readable without knowing what a `RecordServiceOutage` was.
    private static let projectNames = [
        "RecordServiceOutage",
        "RecordPerformSearch",
        "SampleLiveSmokeTests",
        "SampleRecordingTests",
        "FeatureSample3DLiveUITests",
        "RecorderSuiteRegistry",
        "live-sample"
    ]

    /// `Projects/tools/Armador/Sources`, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static var sourcesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .appendingPathComponent("Sources")
    }

    /// `Tuist/ProjectDescriptionHelpers`, `Project.swift` and `Tuist.swift` — climbed the same way.
    ///
    /// The second rejected design lived HERE, not in armador: a `skippedTests:` list generated into five
    /// scheme test actions from a `Module.liveTestSuites` table. This suite's header claimed to pin its
    /// absence while scanning only armador's own sources, so re-adding it left all 240 tests green
    /// (review finding 9.4).
    private static var manifestFiles: [URL] {
        let root = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .deletingLastPathComponent() // tools
            .deletingLastPathComponent() // Projects
            .deletingLastPathComponent() // repository root
        let helpers = (try? swiftFiles(under: root.appendingPathComponent("Tuist/ProjectDescriptionHelpers"))) ?? []
        return helpers
            + ["Project.swift", "Tuist.swift"].map { root.appendingPathComponent($0) }
    }

    /// Every `.swift` file under `directory`.
    ///
    /// The emptiness check lives HERE rather than in each caller (review finding 9.3): three tests
    /// copied the walk without it, so moving this file one directory deeper — or renaming `Sources` —
    /// made their loops iterate nothing and report green, disarming the tripwires with nothing turning
    /// red. A missing directory and a directory with no Swift files both fail now.
    private static func swiftFiles(under directory: URL) throws -> [URL] {
        let files = FileManager.default
            .enumerator(at: directory, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(!files.isEmpty,
                "the #filePath climb must reach \(directory.lastPathComponent) and find Swift files there")
        return files
    }

    @Test("no armador source names one of the project's test suites")
    func noSuiteNames() throws {
        // Given: every Swift file under `Projects/tools/Armador/Sources`.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When: each is searched for a suite name or a retired selection flag.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            for name in Self.projectNames {
                // Then: none of them is there, so no armador code path can hold a suite back or reach
                // one by name. A run reaches a recorder the plain way: `-only-testing:` on the command
                // line, forwarded verbatim.
                #expect(!text.contains(name),
                        "\(file.lastPathComponent) names \(name) — armador carries no project knowledge")
            }
        }
    }

    @Test("no armador source builds a -skip-testing: argument")
    func noSkipTestingArgument() throws {
        // Given: the same sources. `-only-testing:` IS built in one place — `SnapshotRecordPlan`, from
        // the target and suite a caller typed — which is forwarding, not knowledge. A caller may well
        // need a `-skip-testing:` (`test-uitests` pass 2 types one, to keep itself disjoint from passes
        // 1a/1b) and armador forwards it verbatim; armador DECIDING one is what would mean armador
        // decided what to hold back.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When/Then: not one source carries the argument as a string literal.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("\"-skip-testing:"),
                    "\(file.lastPathComponent) builds a -skip-testing: argument")
        }
    }

    @Test("no Tuist manifest generates a skippedTests list into a scheme's test action")
    func noSkippedTestsInSchemeTemplates() throws {
        // Given: the OTHER place the rejected knowledge lived — the manifest tier, which this suite
        // claimed to pin and did not read (9.4). A scheme test action carrying `skippedTests:` is the
        // same regression as a skip list inside armador, one layer down: the run holds a suite back and
        // no command line says so.
        let manifests = Self.manifestFiles
        #expect(!manifests.isEmpty, "the #filePath climb must reach the repository's Tuist manifests")

        // When/Then: neither the helpers nor the two root manifests mention it.
        for file in manifests {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("skippedTests"),
                    "\(file.lastPathComponent) generates a skippedTests list into a scheme test action")
            #expect(!text.contains("-skip-testing:"),
                    "\(file.lastPathComponent) builds a -skip-testing: argument")
        }
    }
}
