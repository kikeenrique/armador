//
//  DocsTasksTests+Package.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

extension DocsTasksTests {
    @Suite("docs --check in a Swift package")
    struct PackageCheck {
        /// A package shaped like armador's: two libraries, a resource target no product names, an
        /// executable, a plugin and a test target.
        static let package = GatheredPackage(
            name: "Tool",
            targets: [
                GatheredPackageTarget(name: "Core", type: "regular", path: "Sources/Core"),
                GatheredPackageTarget(name: "Support", type: "regular", path: "Support"),
                GatheredPackageTarget(name: "tool", type: "executable", path: "Sources/tool"),
                GatheredPackageTarget(name: "Lint", type: "plugin", path: "Plugins/Lint"),
                GatheredPackageTarget(name: "CoreTests", type: "test", path: "Tests/CoreTests")
            ],
            products: ["tool", "Core"]
        )

        @Test("a package's docbuild runs at its root for the Mac, with the app's warnings-as-errors settings")
        func invocation() {
            // Given/When: the arguments for one scheme, one dependency exempt.
            let arguments = DocsCheckInvocation.packageXcodebuildArguments(scheme: "Core", skipTargets: ["Dep"])

            // Then: no workspace, the Mac destination, the check's own DerivedData, then the same settings
            // an app's check passes.
            #expect(Array(arguments.prefix(7)) == [
                "docbuild", "-scheme", "Core", "-destination", "generic/platform=macOS",
                "-derivedDataPath", "build/docc-check"
            ])
            #expect(Array(arguments.dropFirst(7)) == DocsCheckInvocation.buildSettings(skipTargets: ["Dep"]))
            #expect(!arguments.contains("-workspace"))
        }

        @Test("the modules are the library and executable targets, each with the catalog in its own folder")
        func modules() {
            // Given: catalogs for two targets, one of them outside `Sources/`.
            let catalogs = ["Support/Support.docc", "Sources/Core/Core.docc"]

            // When: the modules are found.
            let modules = DocsPackageModules.modules(package: Self.package, catalogPaths: catalogs)

            // Then: manifest order, no plugin or test target; a product's target builds through its own
            // scheme, any other through the package's.
            #expect(modules == [
                DocsPackageModule(name: "Core", folder: "Sources/Core", scheme: "Core", catalog: "Sources/Core/Core.docc"),
                DocsPackageModule(name: "Support", folder: "Support", scheme: "Tool-Package", catalog: "Support/Support.docc"),
                DocsPackageModule(name: "tool", folder: "Sources/tool", scheme: "tool", catalog: nil)
            ])
        }

        @Test("a full check judges the modules with a catalog and names the rest; a named module is judged alone")
        func judged() {
            // Given: one module of three without a catalog.
            let modules = DocsPackageModules.modules(package: Self.package,
                                                     catalogPaths: ["Sources/Core/Core.docc", "Support/Support.docc"])

            // When/Then: no filter judges the two with a catalog and names the third.
            #expect(DocsPackageModules.judged(modules, moduleFilter: nil).map(\.name) == ["Core", "Support"])
            #expect(DocsPackageModules.uncataloguedLine(modules) == "– not checked, no catalog: tool")

            // When/Then: a filter judges its module even without a catalog, and nothing for a stranger.
            #expect(DocsPackageModules.judged(modules, moduleFilter: "tool").map(\.name) == ["tool"])
            #expect(DocsPackageModules.judged(modules, moduleFilter: "CoreTests").isEmpty)
        }

        @Test("every module with a catalog leaves no line about missing ones")
        func allCatalogued() {
            // Given: a catalog in each module's folder.
            let modules = DocsPackageModules.modules(package: Self.package, catalogPaths: [
                "Sources/Core/Core.docc", "Support/Support.docc", "Sources/tool/tool.docc"
            ])

            // When/Then: no line.
            #expect(DocsPackageModules.uncataloguedLine(modules) == nil)
        }

        @Test("a target's diagnostics are the lines under its own folder, made repository-relative")
        func folderDiagnostics() {
            // Given: one diagnostic of the target, its `(in target …)` twin, one of a target whose folder
            // starts the same way, and one of a dependency.
            let log = """
            /repo/Sources/Core/Core.docc/Core.md:3:5: error: 'Missing' doesn't exist at '/Core'
            /repo/Sources/Core/Core.docc/Core.md:3:5: error: 'Missing' doesn't exist at '/Core' (in target 'Core')
            /repo/Sources/CoreExtras/File.swift:1:1: warning: something
            /repo/build/docc-check/SourcePackages/checkouts/dep/Sources/Dep/Dep.md:1:1: warning: other
            """

            // When: the verdict on the target's folder, with xcodebuild failing.
            let verdict = DocsCheckVerdict(folder: "Sources/Core", log: log, exitStatus: 65)

            // Then: only the target's own line, from its folder on.
            #expect(verdict == .diagnostics(["Sources/Core/Core.docc/Core.md:3:5: error: 'Missing' doesn't exist at '/Core'"]))
        }

        @Test("a target with no diagnostic of its own fails on a failed build and passes on a clean one")
        func folderVerdictWithoutDiagnostics() {
            // Given: a log whose only diagnostic belongs to a dependency.
            let log = "/repo/checkouts/dep/Sources/Dep/Dep.md:1:1: error: other\n** BUILD FAILED **\n"

            // When/Then: the exit status decides.
            #expect(DocsCheckVerdict(folder: "Sources/Core", log: log, exitStatus: 0) == .clean)
            #expect(DocsCheckVerdict(folder: "Sources/Core", log: log, exitStatus: 65).failed)
        }

        @Test("catalogs are found in each documented target's folder, a test target's ignored")
        func catalogDiscovery() throws {
            // Given: a package tree with catalogs in a library, the resource target and a test target.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("docs-package-\(UUID().uuidString)")
            defer {
                try? FileManager.default.removeItem(at: root)
            }
            for path in ["Sources/Core/Core.docc", "Support/Support.docc", "Tests/CoreTests/CoreTests.docc"] {
                try FileManager.default.createDirectory(at: root.appendingPathComponent(path), withIntermediateDirectories: true)
            }

            // When: the catalogs are searched.
            let found = DocsPackageModules.catalogPaths(root: root, package: Self.package)

            // Then: the two documented targets' catalogs, sorted.
            #expect(found == ["Sources/Core/Core.docc", "Support/Support.docc"])
        }

        @Test("docs is served in a package, where only its check runs")
        func guardAndStopLine() {
            // Given/When/Then: the guard lets docs through, and the build stops with its own line.
            #expect(SwiftPackageGuard.stopLine(command: "docs", kind: .swiftPackage) == nil)
            #expect(DocsPackageModules.buildStopLine.hasPrefix("✗ docs "))
            #expect(DocsPackageModules.unknownModuleLine("X")
                == "✗ docs --check: X is not a library or executable target of this package.")
        }
    }
}
