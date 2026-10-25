//
//  WrapperHasNoProjectKnowledgeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing

/// armador is a pure wrapper over xcodebuild and carries no project knowledge — no test-suite names,
/// no skip lists, here or in the Tuist manifests; a run that wants one suite types `-only-testing:`
/// (ADR-0028; `specs/build-and-commands.md` § Recording flags).
///
/// Where knowledge lives is invisible to a behavioural test, so this suite reads armador's sources and
/// the manifests through `#filePath` and pins the absence. `--record-replays` is no counter-example:
/// it takes one of Replay's record modes and names no suite (``ReplayRecordMode``).
@Suite("armador carries no project knowledge")
struct WrapperHasNoProjectKnowledgeTests {
    /// Names of this repository's live-network and recorder test suites, a suite registry and a suite
    /// selection flag. None may appear in armador's sources — not even in a comment: the wrapper stays
    /// readable without knowing any of them.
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

    /// `Tuist/ProjectDescriptionHelpers`, `Project.swift` and `Tuist.swift` — climbed the same way,
    /// because a skip list generated into a scheme's test action is the same knowledge one layer down.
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
    /// The emptiness check lives here rather than in each caller, so a moved file or a renamed
    /// `Sources` fails instead of iterating nothing and reporting green.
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
                // one by name.
                #expect(!text.contains(name),
                        "\(file.lastPathComponent) names \(name) — armador carries no project knowledge")
            }
        }
    }

    @Test("no armador source builds a -skip-testing: argument")
    func noSkipTestingArgument() throws {
        // Given: the same sources. `-only-testing:` is built in one place — `SnapshotRecordPlan`, from
        // the target and suite a caller typed — which is forwarding, not knowledge. A caller's own
        // `-skip-testing:` is forwarded verbatim; armador building one would be armador deciding what
        // to hold back.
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
        // Given: the manifest tier. A scheme test action carrying `skippedTests:` holds a suite back
        // with no command line saying so — a skip list one layer below armador.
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
