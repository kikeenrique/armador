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
/// Where knowledge lives is invisible to a behavioural test, so this suite reads armador's sources
/// through `#filePath`, and an app's manifests when one is named (``AppRepository``), and pins the
/// absence. `--record-replays` is no counter-example: it takes one of Replay's record modes and names
/// no suite (``ReplayRecordMode``).
///
/// armador is its own repository, so it cannot name an app's suites by accident the way a vendored
/// copy could; what stays checkable here is that it never builds a skip list.
@Suite("armador carries no project knowledge")
struct WrapperHasNoProjectKnowledgeTests {
    /// The package's `Sources`, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static var sourcesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // the package root
            .appendingPathComponent("Sources")
    }

    /// The app's `Tuist/ProjectDescriptionHelpers`, `Project.swift` and `Tuist.swift`, because a skip
    /// list generated into a scheme's test action is the same knowledge one layer down.
    private static var manifestFiles: [URL] {
        let root = AppRepository.root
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

    @Test("no armador source builds a -skip-testing: argument")
    func noSkipTestingArgument() throws {
        // Given: every Swift file under the package's `Sources`. `-only-testing:` is built in one place — `SnapshotRecordPlan`, from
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

    @Test("no Tuist manifest generates a skippedTests list into a scheme's test action",
          .enabled(if: AppRepository.isAvailable, AppRepository.skipComment))
    func noSkippedTestsInSchemeTemplates() throws {
        // Given: the app's manifest tier. A scheme test action carrying `skippedTests:` holds a suite
        // back with no command line saying so — a skip list one layer below armador.
        let manifests = Self.manifestFiles
        #expect(!manifests.isEmpty, "the app repository must carry Tuist manifests")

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
