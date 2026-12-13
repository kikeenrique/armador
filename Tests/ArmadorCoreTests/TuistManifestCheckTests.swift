//
//  TuistManifestCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// `manifest-check`: the compiler steps over the Tuist manifests and how the modules they need are found.
enum TuistManifestCheckTests {
    @Suite("manifest-check — the compiler steps")
    struct Steps {
        @Test("the helpers compile first into the module the other manifests import, every step with warnings as errors")
        func helpersFirst() {
            // Given: helpers, two top-level manifests and a package manifest.
            let steps = TuistManifestCheckTests.fullCheck().steps

            // When/Then: the helpers step emits the module, sorted sources, and every step promotes warnings.
            #expect(steps.map(\.name) == [
                "Tuist/ProjectDescriptionHelpers",
                "Project.swift",
                "Tuist.swift",
                "Tuist/Package.swift",
                "Tuist/Package.swift (-D TUIST)"
            ])
            #expect(steps[0].arguments == [
                "-swift-version", "6", "-warnings-as-errors", "-F", "/tuist",
                "-module-name", "ProjectDescriptionHelpers", "-parse-as-library", "-emit-module",
                "-emit-module-path", "/repo/build/manifest-check/ProjectDescriptionHelpers.swiftmodule",
                "Tuist/ProjectDescriptionHelpers/BuildEnvironment.swift",
                "Tuist/ProjectDescriptionHelpers/Module.swift"
            ])
            #expect(steps.allSatisfy { $0.arguments.contains("-warnings-as-errors") })
        }

        @Test("a top-level manifest is type-checked against Tuist's framework and the helpers module")
        func rootManifest() {
            // Given: the full check.
            let steps = TuistManifestCheckTests.fullCheck().steps

            // When/Then: Project.swift alone, importing the helpers from the module directory.
            #expect(steps[1].arguments == [
                "-swift-version", "6", "-warnings-as-errors", "-F", "/tuist",
                "-typecheck", "-I", "/repo/build/manifest-check", "Project.swift"
            ])
        }

        @Test("the package manifest is checked as SwiftPM reads it and again as Tuist reads it")
        func packageManifestTwice() {
            // Given: the full check.
            let steps = TuistManifestCheckTests.fullCheck().steps
            let package = [
                "-swift-version", "6", "-warnings-as-errors", "-F", "/tuist", "-typecheck",
                "-I", "/toolchain/usr/lib/swift/pm/ManifestAPI", "-package-description-version", "6.0"
            ]

            // When/Then: without the TUIST condition, then with it and the helpers module.
            #expect(steps[3].arguments == package + ["Tuist/Package.swift"])
            #expect(steps[4].arguments == package + ["-D", "TUIST", "-I", "/repo/build/manifest-check", "Tuist/Package.swift"])
        }

        @Test("with no helpers there is no helpers step and no module to import")
        func noHelpers() {
            // Given: only Project.swift.
            let check = TuistManifestCheck(projectDescriptionDirectory: "/tuist",
                                           packageDescriptionDirectory: "/pm",
                                           moduleDirectory: "/m",
                                           helperFiles: [],
                                           rootManifests: ["Project.swift"],
                                           packageManifest: nil)

            // When/Then: one step, with no `-I`.
            #expect(check.steps == [TuistManifestCheck.Step(
                name: "Project.swift",
                arguments: ["-swift-version", "6", "-warnings-as-errors", "-F", "/tuist", "-typecheck", "Project.swift"]
            )])
        }

        @Test("xcsift lists warnings, fails on one, and prints nothing for a clean step")
        func xcsiftFlags() {
            // Given/When/Then: `-W -E` as the other warning gates read their logs, `-q` for a quiet pass.
            #expect(TuistManifestCheck.xcsiftArguments == ["-w", "-W", "-E", "-f", "toon", "-q"])
        }

        @Test("only a silent, successful compile skips xcsift")
        func xcsiftOnlyWhenSomethingPrinted() {
            // Given/When/Then: silence passes; a warning printed by a successful run, or a failure, is read.
            #expect(!TuistManifestCheck.needsXcsift(compiled: true, output: "\n"))
            #expect(TuistManifestCheck.needsXcsift(compiled: true, output: "Project.swift:3:5: warning: x\n"))
            #expect(TuistManifestCheck.needsXcsift(compiled: false, output: ""))
        }
    }

    @Suite("manifest-check — the tools version")
    struct ToolsVersion {
        @Test("the version is read from the first swift-tools-version comment, after a file header")
        func afterHeader() {
            // Given: the repo's header comment before the tools-version line.
            let text = "//\n//  Package.swift\n//\n\n// swift-tools-version: 6.0\nimport PackageDescription\n"

            // When/Then: the version, without the header in the way.
            #expect(TuistManifestCheck.toolsVersion(in: text) == "6.0")
        }

        @Test("a version with a language suffix or no space is read up to the suffix")
        func suffix() {
            // Given/When/Then: SwiftPM's `;` suffix and the unspaced form.
            #expect(TuistManifestCheck.toolsVersion(in: "// swift-tools-version:5.9;(experimental)\n") == "5.9")
        }

        @Test("a manifest with no tools-version line has none")
        func missing() {
            // Given/When/Then: no such comment.
            #expect(TuistManifestCheck.toolsVersion(in: "import PackageDescription\n") == nil)
        }

        @Test("tools version 6 and later compile in Swift 6, earlier ones in Swift 5")
        func languageMode() {
            // Given/When/Then: the major version decides.
            #expect(TuistManifestCheck.swiftVersion(forToolsVersion: "6.0") == "6")
            #expect(TuistManifestCheck.swiftVersion(forToolsVersion: "6.2") == "6")
            #expect(TuistManifestCheck.swiftVersion(forToolsVersion: "5.10") == "5")
        }
    }

    @Suite("manifest-check — finding the modules")
    struct Locating {
        @Test("ProjectDescription is found beside the tuist executable, links resolved")
        func projectDescriptionBesideTuist() throws {
            // Given: a tuist on PATH that is a link into its install directory, which holds the framework.
            let module = "/installs/tuist/4.0/ProjectDescription.framework/Modules/ProjectDescription.swiftmodule"

            // When: the directory is located.
            let directory = try TuistManifestCheck.projectDescriptionDirectory(
                tuistExecutable: "/shims/tuist",
                resolve: { _ in "/installs/tuist/4.0/tuist" },
                fileExists: { $0 == module }
            )

            // Then: the resolved directory, not the link's.
            #expect(directory == "/installs/tuist/4.0")
        }

        @Test("a Tuist that keeps its module elsewhere fails with the path it expected")
        func projectDescriptionMoved() {
            // Given/When/Then: nothing exists beside the executable.
            #expect(throws: TuistManifestCheckError.projectDescriptionMissing(
                expected: "/opt/tuist/ProjectDescription.framework/Modules/ProjectDescription.swiftmodule"
            )) {
                try TuistManifestCheck.projectDescriptionDirectory(tuistExecutable: "/opt/tuist/tuist",
                                                                   resolve: { $0 },
                                                                   fileExists: { _ in false })
            }
        }

        @Test("no tuist on PATH is its own error")
        func noTuist() {
            // Given/When/Then: the PATH lookup found nothing.
            #expect(throws: TuistManifestCheckError.tuistNotOnPath) {
                try TuistManifestCheck.projectDescriptionDirectory(tuistExecutable: nil)
            }
        }

        @Test("PackageDescription is the toolchain's ManifestAPI directory, from xcrun's swiftc path")
        func packageDescription() throws {
            // Given: `xcrun --find swiftc`'s output, trailing newline included.
            let swiftc = "/Xcode.app/Toolchains/Default.xctoolchain/usr/bin/swiftc\n"
            let expected = "/Xcode.app/Toolchains/Default.xctoolchain/usr/lib/swift/pm/ManifestAPI"

            // When: the directory is located.
            let directory = try TuistManifestCheck.packageDescriptionDirectory(swiftc: swiftc) {
                $0 == "\(expected)/PackageDescription.swiftmodule"
            }

            // Then: the ManifestAPI directory of that toolchain.
            #expect(directory == expected)
        }
    }

    /// A check over every kind of manifest, with fixed module paths.
    static func fullCheck() -> TuistManifestCheck {
        TuistManifestCheck(projectDescriptionDirectory: "/tuist",
                           packageDescriptionDirectory: "/toolchain/usr/lib/swift/pm/ManifestAPI",
                           moduleDirectory: "/repo/build/manifest-check",
                           helperFiles: [
                               "Tuist/ProjectDescriptionHelpers/Module.swift",
                               "Tuist/ProjectDescriptionHelpers/BuildEnvironment.swift"
                           ],
                           rootManifests: ["Project.swift", "Tuist.swift"],
                           packageManifest: .init(path: "Tuist/Package.swift", toolsVersion: "6.0"))
    }
}
