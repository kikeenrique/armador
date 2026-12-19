//
//  CodeStyleHeadersTests+Defaults.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension CodeStyleHeadersTests {
    @Suite("code-style-headers — the default surface and nested packages")
    struct Defaults {
        /// A fresh directory under the system's temporary folder; the caller removes it.
        static func makeRoot() throws -> URL {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("headers-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            return root
        }

        /// Creates the folder `path` under `root`, with an empty `Package.swift` in it when `manifest`.
        static func makeFolder(_ path: String, in root: URL, manifest: Bool = false) throws {
            let folder = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if manifest {
                try "".write(to: folder.appendingPathComponent("Package.swift"), atomically: true, encoding: .utf8)
            }
        }

        @Test("a default path missing from the checkout is left out, and the step runs on the rest")
        func missingDefaultIsLeftOut() throws {
            // Given: a checkout with a modules folder and a Tuist folder, and no `scripts` folder.
            let root = try Self.makeRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            try Self.makeFolder("Projects/Kit/Sources", in: root)
            try Self.makeFolder("Tuist", in: root)
            try "struct Stale {}\n".write(to: root.appendingPathComponent("Projects/Kit/Sources/Stale.swift"),
                                          atomically: true,
                                          encoding: .utf8)

            // When: the default surface is resolved against the checkout and checked.
            let paths = CodeStyleHeaders.presentDefaultPaths(CodeStyleHeaders.defaultPaths, root: root)
            let checked = try CodeStyleHeaders.run(mode: .check,
                                                   paths: paths,
                                                   root: root,
                                                   formatter: CodeStyleHeadersTests.formatter)

            // Then: only the folders that exist remain, and the check reaches the stale file.
            #expect(paths == ["Projects", "Tuist"])
            #expect(checked == ["Projects/Kit/Sources/Stale.swift"])
        }

        @Test("a path named by the caller that does not exist still stops the step")
        func explicitMissingPathStillFails() throws {
            // Given: a checkout with no `scripts` folder.
            let root = try Self.makeRoot()
            defer { try? FileManager.default.removeItem(at: root) }

            // When: the caller names `scripts` explicitly.
            let parsed = try CodeStyleHeaders.parse(["--check", "scripts"], defaults: [])

            // Then: the path is kept, and reading it fails with the message naming it.
            #expect(parsed.paths == ["scripts"])
            #expect(throws: CodeStyleHeaderError.missingPath("scripts")) {
                try CodeStyleHeaders.swiftFiles(in: parsed.paths, root: root)
            }
        }

        @Test("a folder at the first level holding a Package.swift is a nested package; Tuist's and build folders are not")
        func nestedPackagesAtTheFirstLevel() throws {
            // Given: a nested package, Tuist's own package manifest, a build folder holding one, a scratch
            // folder holding one, a package two levels down, and a modules folder with none.
            let root = try Self.makeRoot()
            defer { try? FileManager.default.removeItem(at: root) }
            try Self.makeFolder("Kit", in: root, manifest: true)
            try Self.makeFolder("Tuist", in: root, manifest: true)
            try Self.makeFolder("build", in: root, manifest: true)
            try Self.makeFolder("tmp", in: root, manifest: true)
            try Self.makeFolder("Packages/Deep", in: root, manifest: true)
            try Self.makeFolder("Projects", in: root)

            // When: the nested packages are listed, and added to the default surface.
            let nested = CodeStyleHeaders.nestedPackages(root: root, tuistFolder: "Tuist")
            let paths = CodeStyleHeaders.presentDefaultPaths(["Projects", "Tuist", "scripts"] + nested, root: root)

            // Then: only the first-level package counts, and it joins the surface after the defaults.
            #expect(nested == ["Kit"])
            #expect(paths == ["Projects", "Tuist", "Kit"])
        }

        @Test("a file under a nested package's Sources or Tests folder takes its target's name as its module",
              arguments: [
                  ("Kit/Sources/KitCore/X.swift", "KitCore"),
                  ("Kit/Sources/KitCore/Deeper/X.swift", "KitCore"),
                  ("Kit/Tests/KitCoreTests/X.swift", "KitCoreTests"),
                  ("Kit/Package.swift", "ExampleApp"),
                  ("Kit/Sources/X.swift", "ExampleApp"),
                  ("Other/Sources/Thing/X.swift", "ExampleApp")
              ])
        func nestedPackageModule(path: String, module: String) {
            // Given: an app whose checkout holds the nested package `Kit`.
            let nested = ["Kit"]

            // When/Then: a file in a target's folder takes the target's name; anything else keeps the app's.
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: path, nestedPackages: nested) == module)
        }

        @Test("the header written for a nested package's file names the package's target")
        func nestedPackageHeader() {
            // Given: a formatter for an app holding the nested package `Kit`.
            let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                     copyright: CodeStyleHeadersTests.formatter.copyright,
                                                     appName: CodeStyleHeadersTests.app,
                                                     modulesDirectory: "Projects",
                                                     nestedPackages: ["Kit"])

            // When: a bare file of the target `KitCore` is formatted.
            let formatted = formatter.formattedContents(relativePath: "Kit/Sources/KitCore/A.swift", contents: "struct A {}")

            // Then: the second line names the target.
            #expect(formatted == CodeStyleHeadersTests.header("A.swift", "KitCore", 2031) + "\nstruct A {}\n")
        }
    }
}
