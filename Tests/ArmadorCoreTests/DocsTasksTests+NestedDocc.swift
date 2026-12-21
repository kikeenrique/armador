//
//  DocsTasksTests+NestedDocc.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension DocsTasksTests {
    @Suite("docs --check builds a nested package through swift package and docc convert")
    struct NestedPackageDocc {
        @Test("the package is built once with dump-symbol-graph, at its own path, for its public symbols")
        func dumpArguments() {
            // Given/When: the arguments for the package `Kit` in the repository at `/repo`.
            let arguments = DocsNestedDocc.dumpSymbolGraphArguments(packageFolder: "/repo/Kit")

            // Then: `swift package` pointed at the package, never xcodebuild, and only public symbols.
            #expect(arguments == [
                "package", "--package-path", "/repo/Kit", "dump-symbol-graph", "--minimum-access-level", "public"
            ])
        }

        @Test("the graph folder is the one dump-symbol-graph's output names")
        func namedFolder() {
            // Given: the output of a build that ends by naming where it wrote the graphs.
            let output = """
            [12 / 20] KitCore
            Build complete! (3.10 sec)
            Files written to /repo/Kit/.build/out/symbolgraph
            """

            // When: the folder is read from that output.
            let folder = DocsNestedDocc.symbolGraphFolder(fromOutput: output, packageFolder: "/repo/Kit")

            // Then: the folder the line names, whatever SwiftPM's layout.
            #expect(folder == "/repo/Kit/.build/out/symbolgraph")
        }

        @Test("a relative folder is taken from the package, and output with no such line names none")
        func relativeOrMissingFolder() {
            // Given/When: one output naming a relative folder, one naming none.
            let relative = DocsNestedDocc.symbolGraphFolder(fromOutput: "Files written to .build/x/symbolgraph\n",
                                                            packageFolder: "/repo/Kit")
            let none = DocsNestedDocc.symbolGraphFolder(fromOutput: "Build complete!\n", packageFolder: "/repo/Kit")

            // Then: the relative folder under the package; nil for the other, so the known places are searched.
            #expect(relative == "/repo/Kit/.build/x/symbolgraph")
            #expect(none == nil)
        }

        @Test("with no folder named, the known places are tried: .build/out first, then each triple's, sorted")
        func fallbackFolders() {
            // Given: the entries of a package's `.build`, hidden and build-system ones among them.
            let entries = ["x86_64-apple-macosx", ".lock", "out", "arm64-apple-macosx"]

            // When: the places to try are listed.
            let places = DocsNestedDocc.fallbackSymbolGraphFolders(buildEntries: entries)

            // Then: `out` first, then each other entry's symbol-graph folder, hidden entries left out.
            #expect(places == [
                ".build/out/symbolgraph",
                ".build/arm64-apple-macosx/symbolgraph",
                ".build/x86_64-apple-macosx/symbolgraph"
            ])
        }

        @Test("a module's graphs are its own file and its extension files, never another module's")
        func ownGraphFiles() {
            // Given: the graph folder of a package with `KitCore`, `KitCoreExtras` and a dependency's graph.
            let files = [
                "KitCoreExtras.symbols.json",
                "KitCore@Foundation.symbols.json",
                "Vendor.symbols.json",
                "KitCore.symbols.json",
                "KitCore.symbols.json.tmp"
            ]

            // When: `KitCore`'s files are selected.
            let own = DocsNestedDocc.moduleGraphFiles(module: "KitCore", in: files)

            // Then: its graph and its extension graph, sorted; not the module whose name it prefixes, nor the
            // dependency's.
            #expect(own == ["KitCore.symbols.json", "KitCore@Foundation.symbols.json"])
        }

        @Test("docc converts the catalog with the module's own graphs, warnings as errors, under the check's folder")
        func convertArguments() {
            // Given: the repository root and `KitCore` of the package `Kit`.
            let root = URL(fileURLWithPath: "/repo")
            let graphs = DocsNestedDocc.graphDirectory(root: root, folder: "Kit", module: "KitCore").path
            let archive = DocsNestedDocc.archivePath(root: root, folder: "Kit", module: "KitCore").path

            // When: the arguments to convert its catalog.
            let arguments = DocsNestedDocc.doccConvertArguments(catalog: "/repo/Kit/Sources/KitCore/KitCore.docc",
                                                                module: "KitCore",
                                                                graphDirectory: graphs,
                                                                outputPath: archive)

            // Then: the catalog, a stable name and identifier from the module alone, the module's own graph
            // folder and archive under `build/docc-check/Kit`, and warnings as errors.
            #expect(arguments == [
                "docc", "convert", "/repo/Kit/Sources/KitCore/KitCore.docc",
                "--fallback-display-name", "KitCore",
                "--fallback-bundle-identifier", "docc-check.KitCore",
                "--additional-symbol-graph-dir", "/repo/build/docc-check/Kit/symbol-graphs/KitCore",
                "--output-path", "/repo/build/docc-check/Kit/KitCore.doccarchive",
                "--warnings-as-errors"
            ])
        }

        @Test("a module named on the command line with no catalog is converted from its graphs alone")
        func convertWithoutCatalog() {
            // Given/When: the arguments for a module with no catalog.
            let arguments = DocsNestedDocc.doccConvertArguments(catalog: nil,
                                                                module: "KitExtras",
                                                                graphDirectory: "/g",
                                                                outputPath: "/o")

            // Then: no catalog path follows `convert`; the rest is unchanged.
            #expect(Array(arguments.prefix(3)) == ["docc", "convert", "--fallback-display-name"])
            #expect(arguments.last == "--warnings-as-errors")
        }

        @Test("docc exiting 0 is ok; any other exit fails the module with everything docc printed")
        func doccVerdict() {
            // Given: the output of a failed conversion, with blank lines.
            let log = """
            error: 'Gone' doesn't exist at '/KitCore'
             --> KitCore.md:3:12-3:16

            Error: An error was encountered while compiling documentation
            """

            // When: the verdicts on that output with exit 1, on any output with exit 0, and on silence.
            let failed = DocsCheckVerdict(doccLog: log, exitStatus: 1)
            let clean = DocsCheckVerdict(doccLog: "Finished\n", exitStatus: 0)
            let silent = DocsCheckVerdict(doccLog: "", exitStatus: 3)

            // Then: the failure shows docc's lines without the blank one, ok passes, and silence still fails.
            #expect(failed == .diagnostics([
                "error: 'Gone' doesn't exist at '/KitCore'",
                " --> KitCore.md:3:12-3:16",
                "Error: An error was encountered while compiling documentation"
            ]))
            #expect(failed.statusLine(module: "KitCore").hasSuffix(" FAILED"))
            #expect(clean == .clean)
            #expect(silent == .diagnostics(["docc exited 3 with no output"]))
        }

        @Test("a package that does not build fails every module, its build errors shown once")
        func packageBuildFailure() {
            // Given: the output of a failed `dump-symbol-graph`.
            let log = """
            [3 / 9] KitCore
            /repo/Kit/Sources/KitCore/File.swift:1:1: error: cannot find 'Gone' in scope
            error: fatalError
            """

            // When: the verdicts on the package's two modules.
            let verdicts = DocsNestedDocc.buildFailedVerdicts(modules: ["KitCore", "KitExtras"], log: log, status: 1)

            // Then: both fail; the first carries the error and the tail, the second only a pointer to them.
            #expect(verdicts.map(\.failed) == [true, true])
            #expect(verdicts[0].detailLines.filter { $0.contains("cannot find 'Gone'") }.count == 2)
            #expect(verdicts[1].detailLines == ["    (the package's build output is shown under its first module)"])
            #expect(verdicts[1].statusLine(module: "KitExtras").contains("dump-symbol-graph exited 1"))
        }
    }
}
