//
//  CodeStyleCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

/// `code-style-check`: the paths it shares with the fix, each tool's argv, the parts and their outcome.
enum CodeStyleCheckTests {
    @Suite("code-style-check — the paths")
    struct Paths {
        @Test("a source folder outside the default paths joins them once; one inside, the root and one outside the repo do not")
        func foldersOutside() {
            // Given: an app with its modules in `Projects`, one target in a root `Sources`, one folder below
            // that, the root itself and a folder beside the repository.
            let folders = ["Projects/Kit/Sources", "Sources/App", "Sources", "Sources", "", "../Shared", "ProjectsExtra"]

            // When: the folders the default paths miss are asked for.
            let outside = CodeStyleFixInvocation.foldersOutside(["Projects", "Tuist"], among: folders)

            // Then: each once, the nested one read with its parent; a common name prefix is not a parent.
            #expect(outside == ["ProjectsExtra", "Sources"])
        }

        @Test("in an app the Tuist manifests and a nested package's Package.swift are manifests, at any depth")
        func splitInAnApp() {
            // Given: a workspace and a project below `Apps`, `Tuist/` at the root, a nested package and a tool.
            let manifests = TuistManifestPaths(tuistDirectory: "Apps",
                                               tuistFolder: "Tuist",
                                               projectDirectories: ["Apps/Example"],
                                               hasWorkspace: true)
            let files = [
                "Apps/Example/Project.swift", "Apps/Example/Sources/A.swift", "Apps/Workspace.swift",
                "Kit/Package.swift", "Kit/Sources/Kit/B.swift", "Tuist.swift",
                "Tuist/ProjectDescriptionHelpers/Module.swift", "tools/probe.swift"
            ]

            // When: they are split.
            let split = CodeStyleCheckInvocation.split(files: files,
                                                       manifests: manifests,
                                                       package: nil,
                                                       nestedPackages: ["Kit"])

            // Then: the full rule set reads the code, the custom rules alone the manifests; none is lost.
            #expect(split.sources == ["Apps/Example/Sources/A.swift", "Kit/Sources/Kit/B.swift", "tools/probe.swift"])
            #expect(Set(split.sources + split.manifests) == Set(files))
        }

        @Test("in a Swift package only the root Package.swift is a manifest")
        func splitInAPackage() {
            // Given: a package whose sources hold files named like Tuist manifests.
            let package = GatheredPackage(name: "Tool", targets: [], products: [])
            let files = ["Package.swift", "Sources/Tool/Project.swift", "Tuist/A.swift"]

            // When: they are split.
            let split = CodeStyleCheckInvocation.split(files: files,
                                                       manifests: .rootLayout,
                                                       package: package,
                                                       nestedPackages: [])

            // Then: only the package's own manifest is one.
            #expect(split.manifests == ["Package.swift"])
            #expect(split.sources == ["Sources/Tool/Project.swift", "Tuist/A.swift"])
        }

        @Test("SwiftLint's files leave out .build, Derived and tmp, and a path that does not exist stops the run")
        func lintFiles() throws {
            // Given: a checkout with one source and one file in each folder that is not the app's code.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("style-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            for path in [
                "Projects/Kit/Sources/A.swift", "Projects/Kit/Derived/B.swift", "Projects/Kit/.build/C.swift",
                "Projects/tmp/D.swift", "Tuist/Package.swift", "Tuist/.build/E.swift"
            ] {
                let url = root.appendingPathComponent(path)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try "let value = 1\n".write(to: url, atomically: true, encoding: .utf8)
            }

            // When: the files under the two folders are listed.
            let files = try CodeStyleCheckInvocation.lintFiles(in: ["Projects", "Tuist"],
                                                               root: root,
                                                               manifests: .rootLayout,
                                                               package: nil,
                                                               nestedPackages: [])

            // Then: only the app's own remain, repository-relative, and a missing path is an error.
            #expect(files.sources == ["Projects/Kit/Sources/A.swift"])
            #expect(files.manifests == ["Tuist/Package.swift"])
            #expect(throws: CodeStyleHeaderError.missingPath("Nowhere")) {
                try CodeStyleCheckInvocation.lintFiles(in: ["Nowhere"],
                                                       root: root,
                                                       manifests: .rootLayout,
                                                       package: nil,
                                                       nestedPackages: [])
            }
        }
    }

    @Suite("code-style-check — the tools")
    struct Tools {
        @Test("SwiftFormat gets the fix's paths, settings and exclusions, and --lint, so it writes nothing")
        func swiftFormat() {
            // Given: the fix's argv.
            let fix = CodeStyleFixInvocation.swiftFormatArguments(paths: ["Projects", "tools"], appConfigurationExists: true)

            // When/Then: the check's differs by --lint alone.
            #expect(CodeStyleCheckInvocation.swiftFormatArguments(fixArguments: fix) == ["--lint"] + fix)
        }

        @Test("SwiftLint runs every rule over the sources, and each custom rule by name over the manifests")
        func swiftLint() {
            // Given: an app's lint file with a rule of its own, and two shared custom rules.
            let config = SwiftLintConfigFile(contents: "custom_rules:\n  rule_own:\n    regex: 'x'\n")
            let rules = SwiftLintConfigCheck.allCustomRuleIds(config: config, sharedRuleIds: ["rule_a", "rule_b"])
            let common = ["lint", "--strict", "--quiet", "--config", ".swiftlint.yml", "--force-exclude"]

            // When: the two argv are composed.
            let sources = CodeStyleCheckInvocation.sourceLintArguments(files: ["A.swift"])
            let manifests = CodeStyleCheckInvocation.manifestLintArguments(files: ["Project.swift"], rules: rules)

            // Then: no rule is selected for the sources; the app's own and the shared ones are for the manifests.
            #expect(sources == common + ["A.swift"])
            #expect(manifests == common + [
                "--only-rule", "rule_own", "--only-rule", "rule_a", "--only-rule", "rule_b", "Project.swift"
            ])
        }

        @Test("each missing tool is one line that says where it is pinned")
        func missingTools() {
            // Given/When: a PATH with SwiftFormat only, then one with both.
            let lines = CodeStyleCheckInvocation.missingToolLines { $0 == "swiftformat" }

            // Then: one line for SwiftLint; none when both are there.
            #expect(lines == [
                "✗ code-style-check: swiftlint is not on PATH — pin it under [tools] in mise.toml and run `mise install`"
            ])
            #expect(CodeStyleCheckInvocation.missingToolLines { _ in true }.isEmpty)
        }

        @Test("the Markdown part reads every tracked page but the frozen archive")
        func markdownPages() {
            // Given/When/Then: git's own listing, with the archive's folder excluded.
            #expect(MarkdownSpanCheckFiles.livingPagesGitArguments
                == ["ls-files", "-z", "--", "*.md", ":(exclude)documentation/roadmap/archive"])
        }
    }

    @Suite("code-style-check — the parts and the outcome")
    struct Outcome {
        @Test("a full run has every part in order; a part whose subject the repository lacks is left out")
        func parts() {
            // Given/When: an app with everything, then a repository with no board, matrix or manifest.
            let full = CodeStyleCheckPart.parts(pathsTyped: false,
                                                hasRoadmap: true,
                                                hasTestMatrix: true,
                                                hasSources: true,
                                                hasManifests: true)
            let bare = CodeStyleCheckPart.parts(pathsTyped: false,
                                                hasRoadmap: false,
                                                hasTestMatrix: false,
                                                hasSources: true,
                                                hasManifests: false)

            // Then: the fixed order, and the same order without the three.
            #expect(full == CodeStyleCheckPart.allCases)
            #expect(bare == [.supportFiles, .lintConfiguration, .headers, .markdown, .format, .sourceLint])
        }

        @Test("typed paths leave only the parts that read Swift files")
        func typedPaths() {
            // Given/When: a run over a path that holds sources and no manifest.
            let parts = CodeStyleCheckPart.parts(pathsTyped: true,
                                                 hasRoadmap: true,
                                                 hasTestMatrix: true,
                                                 hasSources: true,
                                                 hasManifests: false)

            // Then: the headers, the formatter and the full rule set.
            #expect(parts == [.headers, .format, .sourceLint])
        }

        @Test("a failing part stops no other: every part runs, the exit status is 1 and each failure has its line")
        func failingParts() async {
            // Given: four parts, the first and the third failing.
            var ran: [CodeStyleCheckPart] = []
            let failing: Set<CodeStyleCheckPart> = [.headers, .format]

            // When: they are run.
            let run = await CodeStyleCheckRun([.headers, .markdown, .format, .sourceLint]) { part in
                ran.append(part)
                return !failing.contains(part)
            }

            // Then: all four ran, the run fails, and the summary names the two with their remedy.
            #expect(ran == [.headers, .markdown, .format, .sourceLint])
            #expect(run.failed == [.headers, .format])
            #expect(run.exitCode == 1)
            #expect(run.closingLines(pathsTyped: false) == [
                "✗ code-style-check: 2 of 4 parts failed:",
                "  • file headers — run `mise run code-style-fix`",
                "  • SwiftFormat — run `mise run code-style-fix`"
            ])
        }

        @Test("a passing run exits 0 with one line, which says so when it was narrowed to typed paths")
        func passing() async {
            // Given/When: two parts that pass.
            let run = await CodeStyleCheckRun([.format, .sourceLint]) { _ in true }

            // Then: exit 0, one line, and a narrowed run is not taken for the full check.
            #expect(run.exitCode == 0)
            #expect(run.closingLines(pathsTyped: false) == ["✓ code-style-check: 2 parts passed"])
            #expect(run.closingLines(pathsTyped: true)
                == ["✓ code-style-check: 2 parts passed (the paths given only; the full check takes none)"])
        }
    }
}
