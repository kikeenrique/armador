//
//  DocsTasksTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// The DocC task family: `docs [--articles-only] [--clean] [--check [Module]]`, `docs-export`,
/// `docs-serve` and `docs-setup`.
enum DocsTasksTests {
    @Suite("docs arguments")
    struct Options {
        @Test("no argument builds the full archive and checks nothing")
        func defaults() {
            // Given/When: no argument.
            let options = DocsOptions.parse([])

            // Then: every switch is off and no module is named.
            #expect(options == DocsOptions())
        }

        @Test("the three switches are read anywhere, an unknown -- flag is ignored, the last other argument names the module")
        func switchesAndModule() {
            // Given/When: the switches mixed with an unknown flag and two module names.
            let options = DocsOptions.parse([
                "DesignSystem",
                "--check",
                "--verbose",
                "--clean",
                "PersistenceKit",
                "--articles-only"
            ])

            // Then: every switch is on, the unknown flag changed nothing, and the last module wins.
            #expect(options == DocsOptions(articlesOnly: true, clean: true, check: true, moduleFilter: "PersistenceKit"))
        }

        @Test("an empty argument clears the module, and a single-dash argument is a module name, as in the shell task")
        func emptyAndSingleDash() {
            // Given/When: a module followed by an empty argument, and a single-dash argument.
            let cleared = DocsOptions.parse(["--check", "DesignSystem", ""])
            let dashed = DocsOptions.parse(["-x"])

            // Then: the empty argument leaves no module; `-x` is not a `--` flag, so it names one.
            #expect(cleared.moduleFilter == nil)
            #expect(dashed.moduleFilter == "-x")
        }
    }

    @Suite("docs catalogs")
    struct Catalogs {
        @Test("catalogs are the *.docc directories at most three levels under Projects/, sorted, symbolic links skipped")
        func discovery() throws {
            // Given: catalogs at depth 3 (two modules), one at depth 4, a .docc FILE, and a link to a catalog.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("docs-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            let manager = FileManager.default
            for directory in [
                "Projects/PersistenceKit/Sources/PersistenceKit.docc",
                "Projects/Application/Sources/Application.docc",
                "Projects/tools/Armador/Sources/Deep.docc"
            ] {
                try manager.createDirectory(at: root.appendingPathComponent(directory), withIntermediateDirectories: true)
            }
            try Data().write(to: root.appendingPathComponent("Projects/Application/Sources/Stray.docc"))
            try manager.createSymbolicLink(atPath: root.appendingPathComponent("Projects/Application/Linked.docc").path,
                                           withDestinationPath: root
                                               .appendingPathComponent("Projects/Application/Sources/Application.docc")
                                               .path)

            // When: the catalogs are found and named.
            let paths = DocsCatalogs.catalogPaths(root: root)
            let modules = DocsCatalogs.moduleNames(catalogPaths: paths)

            // Then: the two depth-3 directories only, in order, named after their catalogs.
            #expect(paths == [
                "Projects/Application/Sources/Application.docc",
                "Projects/PersistenceKit/Sources/PersistenceKit.docc"
            ])
            #expect(modules == ["Application", "PersistenceKit"])
        }

        @Test("names sort as sort(1) does here: case folded, then bytes")
        func order() {
            // Given: names that differ in case and a prefix.
            let names = ["b", "ApplicationCore", "a", "Application", "B"]

            // When: they are sorted in the catalogs' order.
            let sorted = names.sorted(by: DocsCatalogs.order)

            // Then: the prefix first, case folded, uppercase before lowercase on a tie.
            #expect(sorted == ["a", "Application", "ApplicationCore", "B", "b"])
        }
    }

    @Suite("docs --check invocation")
    struct CheckInvocation {
        @Test("DOCC_SKIP_TARGETS lists the exempt targets in order, spaces around commas trimmed, empty entries dropped")
        func skipTargetsParsed() {
            // Given: a list with spaces around its commas and empty entries.
            let environment = ["DOCC_SKIP_TARGETS": " First ,Second,, ,Third, "]

            // When: the exempt targets are read.
            let targets = DocsCheckInvocation.skipTargets(environment: environment)

            // Then: the three names, trimmed, in their order.
            #expect(targets == ["First", "Second", "Third"])
        }

        @Test("DOCC_SKIP_TARGETS unset, empty or only separators exempts no target")
        func skipTargetsAbsent() {
            // Given/When/Then: no variable, an empty one and one of separators only.
            #expect(DocsCheckInvocation.skipTargets(environment: [:]).isEmpty)
            #expect(DocsCheckInvocation.skipTargets(environment: ["DOCC_SKIP_TARGETS": ""]).isEmpty)
            #expect(DocsCheckInvocation.skipTargets(environment: ["DOCC_SKIP_TARGETS": " , ,"]).isEmpty)
        }

        @Test("a module's docbuild scopes --warnings-as-errors by target name and marks each skipped target lenient")
        func xcodebuildArguments() {
            // Given/When: the argv for one module with two skipped targets.
            let arguments = DocsCheckInvocation.xcodebuildArguments(module: "DesignSystem", skipTargets: ["First", "Second"])

            // Then: the docbuild argv, in its order, every skipped target named.
            #expect(arguments == [
                "docbuild",
                "-workspace", "ExampleApp.xcworkspace",
                "-scheme", "DesignSystem",
                "-destination", "generic/platform=iOS Simulator",
                "-derivedDataPath", "build/docc-check",
                "OTHER_DOCC_FLAGS=$(EXAMPLEAPP_DOCC_FLAGS_$(EXAMPLEAPP_DOCC_MODE_$(TARGET_NAME):default=STRICT))",
                "EXAMPLEAPP_DOCC_FLAGS_STRICT=--warnings-as-errors",
                "EXAMPLEAPP_DOCC_MODE_First=LENIENT",
                "EXAMPLEAPP_DOCC_MODE_Second=LENIENT"
            ])
        }

        @Test("with no skipped target every target is held to warnings-as-errors")
        func xcodebuildArgumentsWithoutSkips() {
            // Given/When: the build settings with no skipped target.
            let settings = DocsCheckInvocation.buildSettings(skipTargets: [])

            // Then: only the scoping settings; no target gets the lenient mode.
            #expect(settings == [
                "OTHER_DOCC_FLAGS=$(EXAMPLEAPP_DOCC_FLAGS_$(EXAMPLEAPP_DOCC_MODE_$(TARGET_NAME):default=STRICT))",
                "EXAMPLEAPP_DOCC_FLAGS_STRICT=--warnings-as-errors"
            ])
        }

        @Test("the Application module is checked through the ExampleApp scheme; every other module through its own")
        func scheme() {
            // Given/When/Then: the one exception and an ordinary module.
            #expect(DocsCheckInvocation.scheme(for: "Application") == "ExampleApp")
            #expect(DocsCheckInvocation.scheme(for: "PersistenceKit") == "PersistenceKit")
        }

        @Test("the headline names the module when one is given; the closing lines name the failed or the judged modules")
        func lines() {
            // Given/When/Then: the headline with and without a module, the failure line and the pass line.
            #expect(DocsCheckInvocation.headline(moduleFilter: nil) == "Checking DocC (warnings-as-errors)...")
            #expect(DocsCheckInvocation.headline(moduleFilter: "DesignSystem")
                == "Checking DocC (warnings-as-errors) — DesignSystem...")
            #expect(DocsCheckInvocation.failureLine(failed: ["A", "B"]) == "DocC check FAILED: A B")
            #expect(DocsCheckInvocation.passLine(modules: ["A", "KitCore"])
                == "DocC check passed — warnings-clean: A KitCore.")
        }

        @Test("a check that judged no module says so instead of passing on a count of zero")
        func passLineWithNothingJudged() {
            // Given/When: no module judged, as in an app with no catalog anywhere.
            let line = DocsCheckInvocation.passLine(modules: [])

            // Then: the line says plainly that nothing was judged.
            #expect(line == "DocC check passed — nothing judged: no module has a catalog.")
        }
    }

    @Suite("docs --check verdict")
    struct CheckVerdict {
        static let ownWarning =
            "/repo/Projects/DesignSystem/Sources/DesignSystem.docc/DesignSystem.md:9:5: warning: 'Gone' doesn't exist"

        @Test("only the module's own diagnostics count: a dependency's, a target-annotated copy and plain lines are dropped")
        func moduleDiagnostics() {
            // Given: the module's warning twice (once target-annotated), an error, a dependency's warning and noise.
            let log = """
            note: Building targets
            \(Self.ownWarning)
            \(Self.ownWarning) (in target 'DesignSystem' from project 'DesignSystem')
            /repo/Projects/DesignSystem/Sources/A.swift:3:1: error: bad link
            /repo/Projects/PlatformBridgeKit/Sources/P.swift:1:1: warning: theirs
            \(Self.ownWarning)
            """

            // When: the verdict is read with a zero exit.
            let verdict = DocsCheckVerdict(module: "DesignSystem", log: log, exitStatus: 0)

            // Then: the module's two distinct diagnostics, repo-relative, sorted, and the module failed.
            #expect(verdict == .diagnostics([
                "Projects/DesignSystem/Sources/A.swift:3:1: error: bad link",
                "Projects/DesignSystem/Sources/DesignSystem.docc/DesignSystem.md:9:5: warning: 'Gone' doesn't exist"
            ]))
            #expect(verdict.failed)
            #expect(verdict.statusLine(module: "DesignSystem") == "  DesignSystem                   FAILED")
            #expect(verdict.detailLines.first == "    Projects/DesignSystem/Sources/A.swift:3:1: error: bad link")
        }

        @Test("a failed build with no diagnostic of the module's own fails, reporting its error lines and its tail")
        func buildFailedWithoutDiagnostics() {
            // Given: a log whose only error is outside the module, ending with a newline.
            let log = "line 1\nxcodebuild: error: The workspace does not contain a scheme named X.\n** BUILD FAILED **\n"

            // When: the verdict is read with exit 65.
            let verdict = DocsCheckVerdict(module: "X", log: log, exitStatus: 65)

            // Then: the build failure, its error line, then the whole (short) log as the tail.
            #expect(verdict == .buildFailed(status: 65,
                                            errors: ["xcodebuild: error: The workspace does not contain a scheme named X."],
                                            tail: [
                                                "line 1",
                                                "xcodebuild: error: The workspace does not contain a scheme named X.",
                                                "** BUILD FAILED **"
                                            ]))
            #expect(verdict.statusLine(module: "X")
                == "  X                              FAILED (xcodebuild exited 65 with no module diagnostics)")
            #expect(verdict.detailLines.count == 4)
        }

        @Test("error lines and the tail stop at twenty")
        func reportedLineCount() {
            // Given: thirty distinct error lines.
            let log = (10 ..< 40).map { "f.swift:\($0): error: e" }.joined(separator: "\n")

            // When: the log's error lines and tail are read.
            let errors = DocsCheckLog.errorLines(in: log)
            let tail = DocsCheckLog.tail(of: log)

            // Then: the first twenty sorted, and the last twenty lines.
            #expect(errors.count == 20)
            #expect(errors.first == "f.swift:10: error: e")
            #expect(tail.count == 20)
            #expect(tail.first == "f.swift:20: error: e")
        }

        @Test("a clean build with a zero exit passes")
        func clean() {
            // Given/When: a log with no diagnostic and a zero exit.
            let verdict = DocsCheckVerdict(module: "DesignSystem", log: "** BUILD DOCUMENTATION SUCCEEDED **\n", exitStatus: 0)

            // Then: ok, with nothing underneath.
            #expect(verdict == .clean)
            #expect(verdict.statusLine(module: "DesignSystem") == "  DesignSystem                   ok")
            #expect(verdict.detailLines.isEmpty)
        }
    }

    @Suite("docs build invocation")
    struct BuildInvocation {
        @Test("the full build doc-builds the workspace scheme into build/docc, suffixed beside a project's twin", arguments: [
            (["ExampleApp", "ExampleApp-Tests"], "ExampleApp-Workspace"),
            (["ExampleApp", "ExampleApp-Workspace"], "ExampleApp-Workspace (ExampleApp Workspace)")
        ])
        func xcodebuildArguments(projectSchemes: [String], scheme: String) {
            // Given: an app whose projects hold `projectSchemes`.
            let context = AppContext(name: "ExampleApp", projectSchemes: projectSchemes)

            // When: the docbuild argv is composed.
            let arguments = DocsBuildInvocation.xcodebuildArguments(context: context)

            // Then: the argv, verbatim, with the scheme named as Xcode lists it.
            #expect(arguments == [
                "docbuild",
                "-workspace", "ExampleApp.xcworkspace",
                "-scheme", scheme,
                "-destination", "generic/platform=iOS Simulator",
                "-derivedDataPath", "build/docc"
            ])
        }

        @Test("without gathered facts the full build names the placeholder's bare workspace scheme")
        func placeholderScheme() {
            // Given: a test process, which loads no facts, so no project scheme is known.
            // When / Then: the scheme named with no context given carries no suffix.
            #expect(DocsBuildInvocation.workspaceScheme() == "ExampleApp-Workspace")
        }

        @Test("docc convert and merge run through xcrun with the shell task's flags")
        func doccArguments() {
            // Given/When: a convert and a merge argv.
            let convert = DocsBuildInvocation.convertArguments(
                catalog: "Projects/A/Sources/A.docc",
                module: "A",
                output: "/s/A.doccarchive"
            )
            let merge = DocsBuildInvocation.mergeArguments(archives: ["/s/A.doccarchive", "/s/B.doccarchive"])

            // Then: the fallback bundle identity, and the merged archive with its synthesized landing page.
            #expect(convert == [
                "docc", "convert", "Projects/A/Sources/A.docc",
                "--output-path", "/s/A.doccarchive",
                "--fallback-bundle-identifier", "com.example.A",
                "--fallback-bundle-version", "1.0"
            ])
            #expect(merge == [
                "docc", "merge", "/s/A.doccarchive", "/s/B.doccarchive",
                "--output-path", "documentation/docc/merged.doccarchive",
                "--synthesized-landing-page-name", "ExampleApp"
            ])
        }

        @Test("only the archives of modules with a catalog are merged, sorted by path")
        func archivesToMerge() {
            // Given: our archives and a dependency's, out of order.
            let products = [
                "build/docc/Build/Products/Debug-iphonesimulator/PersistenceKit.doccarchive",
                "build/docc/Build/Products/Debug-iphonesimulator/XMLCoder.doccarchive",
                "build/docc/Build/Products/Debug-iphonesimulator/Application.doccarchive"
            ]

            // When: the archives to merge are chosen.
            let archives = DocsBuildInvocation.archivesToMerge(products: products, modules: ["Application", "PersistenceKit"])

            // Then: ours only, in order.
            #expect(archives == [
                "build/docc/Build/Products/Debug-iphonesimulator/Application.doccarchive",
                "build/docc/Build/Products/Debug-iphonesimulator/PersistenceKit.doccarchive"
            ])
        }

        @Test("the build's lines read as the shell task's")
        func lines() {
            // Given/When/Then: every line a build prints.
            #expect(DocsBuildInvocation
                .headline(articlesOnly: true) == "Building documentation (articles-only, no xcodebuild)...")
            #expect(DocsBuildInvocation.headline(articlesOnly: false) == "Building documentation (full)...")
            #expect(DocsBuildInvocation.convertedLine(module: "A") == "  Converted: A")
            #expect(DocsBuildInvocation.warningsNote(count: 0) == nil)
            #expect(DocsBuildInvocation
                .warningsNote(count: 2) == "Note: 2 module(s) emitted warnings. See documentation/docc/logs/")
            #expect(DocsBuildInvocation.mergedLine(count: 20) == "Merged 20 modules → documentation/docc/merged.doccarchive")
            #expect(DocsBuildInvocation.serveHintLine == "Run: armador docs-serve")
            #expect(DocsLayout.completedLine(seconds: 7) == "Completed in 7 seconds")
            #expect(DocsLayout.cleanedPaths == ["documentation/docc/merged.doccarchive", "documentation/docc/site", "build/docc"])
        }
    }
}
