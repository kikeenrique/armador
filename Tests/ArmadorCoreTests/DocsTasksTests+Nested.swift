//
//  DocsTasksTests+Nested.swift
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
    @Suite("docs --check on a Swift package nested in an app")
    struct NestedPackageCheck {
        /// A package nested in the app's repository as `Kit`, as `dump-package` describes it: its folders
        /// relative to the package. Two libraries, one of them named by no product, and a test target.
        static let package = GatheredPackage(
            name: "Kit",
            targets: [
                GatheredPackageTarget(name: "KitCore", type: "regular", path: "Sources/KitCore"),
                GatheredPackageTarget(name: "KitExtras", type: "regular", path: "Sources/KitExtras"),
                GatheredPackageTarget(name: "KitCoreTests", type: "test", path: "Tests/KitCoreTests")
            ],
            products: ["KitCore"]
        )

        /// `Kit` with a catalog in `KitCore` only.
        static let kit = DocsNestedPackage(folder: "Kit", package: package, catalogPaths: ["Kit/Sources/KitCore/KitCore.docc"])

        @Test("a nested package's documented modules carry repository-relative folders and catalogs")
        func rerootedModules() {
            // Given/When: the package `Kit` and its one catalog, as the check finds them.
            let modules = Self.kit.modules

            // Then: each folder sits under `Kit/`, the catalog lands on its own target, and the schemes are
            // the package's own.
            #expect(modules == [
                DocsPackageModule(name: "KitCore",
                                  folder: "Kit/Sources/KitCore",
                                  scheme: "KitCore",
                                  catalog: "Kit/Sources/KitCore/KitCore.docc"),
                DocsPackageModule(name: "KitExtras", folder: "Kit/Sources/KitExtras", scheme: "Kit-Package", catalog: nil)
            ])
        }

        @Test("a full check judges the app's modules, then each nested module that has a catalog")
        func fullCheck() {
            // Given: an app with two catalogued modules, `Kit` with one catalogued module, and a package with
            // no catalog at all.
            let bare = DocsNestedPackage(folder: "Other", package: Self.package, catalogPaths: [])

            // When: the plan of a check with no filter.
            let plan = DocsCheckPlan(moduleFilter: nil, catalogModules: ["Application", "Feature"], nested: [Self.kit, bare])

            // Then: the app's modules through the workspace, `KitCore` through its package, and nothing of
            // the package without a catalog.
            #expect(plan.appModules == ["Application", "Feature"])
            #expect(plan.packages == [DocsNestedPackage(folder: "Kit", modules: [Self.kit.modules[0]])])
            #expect(plan.moduleNames == ["Application", "Feature", "KitCore"])
        }

        @Test("an app with no catalog, in its modules or in a nested package, judges nothing")
        func nothingToJudge() {
            // Given: no app catalog and a nested package without one.
            let bare = DocsNestedPackage(folder: "Kit", package: Self.package, catalogPaths: [])

            // When: the plan of a check with no filter.
            let plan = DocsCheckPlan(moduleFilter: nil, catalogModules: [], nested: [bare])

            // Then: nothing is judged, so the check passes on the line that says so.
            #expect(plan.moduleNames.isEmpty)
            #expect(plan.packages.isEmpty)
        }

        @Test("a module filter naming a nested module goes through its package; any other name through the workspace")
        func filterRouting() {
            // Given/When: a filter naming a nested module without a catalog, then one naming an app module.
            let nested = DocsCheckPlan(moduleFilter: "KitExtras", catalogModules: ["Application"], nested: [Self.kit])
            let app = DocsCheckPlan(moduleFilter: "Feature", catalogModules: ["Application"], nested: [Self.kit])

            // Then: the nested module is judged alone through its package, as a root package's named
            // target is; the app's module through the workspace alone.
            #expect(nested.appModules.isEmpty)
            #expect(nested.packages == [DocsNestedPackage(folder: "Kit", modules: [Self.kit.modules[1]])])
            #expect(app.appModules == ["Feature"])
            #expect(app.packages.isEmpty)
        }

        @Test("a package with several catalogued modules is judged as one package holding each of them, in order")
        func severalCatalogues() {
            // Given: `Kit` with a catalog in each of its two libraries.
            let catalogs = ["Kit/Sources/KitCore/KitCore.docc", "Kit/Sources/KitExtras/KitExtras.docc"]
            let both = DocsNestedPackage(folder: "Kit", package: Self.package, catalogPaths: catalogs)

            // When: the plan of a check with no filter.
            let plan = DocsCheckPlan(moduleFilter: nil, catalogModules: ["Application"], nested: [both])

            // Then: one package, so it is built once, holding both modules with their catalogs, after the
            // app's own module.
            #expect(plan.packages.count == 1)
            #expect(plan.packages[0].modules.map(\.catalog) == catalogs)
            #expect(plan.moduleNames == ["Application", "KitCore", "KitExtras"])
        }

        @Test("catalogs are found under the nested package's folder and named from the repository's root")
        func catalogDiscovery() throws {
            // Given: a repository holding `Kit` with a catalog in one library and one in its test target.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("docs-nested-\(UUID().uuidString)")
            defer {
                try? FileManager.default.removeItem(at: root)
            }
            for path in ["Kit/Sources/KitCore/KitCore.docc", "Kit/Tests/KitCoreTests/KitCoreTests.docc"] {
                try FileManager.default.createDirectory(at: root.appendingPathComponent(path), withIntermediateDirectories: true)
            }

            // When: the catalogs are searched.
            let found = DocsNestedPackage.catalogPaths(folder: "Kit", package: Self.package, root: root)

            // Then: the library's catalog, repository-relative.
            #expect(found == ["Kit/Sources/KitCore/KitCore.docc"])
        }
    }
}
