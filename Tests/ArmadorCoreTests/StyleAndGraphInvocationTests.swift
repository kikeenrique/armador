//
//  StyleAndGraphInvocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The argv of the two armador commands that only compose and run a tool: modules-graph and code-style-fix.
enum StyleAndGraphInvocationTests {
    @Suite("modules-graph invocation")
    struct ModulesGraph {
        @Test("tuist graph renders the product graph as PNG into the given directory, without opening it")
        func tuistArguments() {
            // Given/When: the argv for a project root and an output directory.
            let arguments = ModulesGraphInvocation.tuistArguments(projectPath: "/repo", outputDirectory: "/repo/out")

            // Then: the product-graph flags, plus the project path tuist reads.
            #expect(arguments == [
                "graph", "--format", "png", "--skip-test-targets", "--skip-external-dependencies", "--no-open",
                "--path", "/repo", "--output-path", "/repo/out"
            ])
        }

        @Test("tuist's graph.png is kept as modules-graph.png in the Application DocC resources")
        func paths() {
            // Given/When/Then: the file names and the destination the docs link.
            #expect(ModulesGraphInvocation.generatedFile == "graph.png")
            #expect(ModulesGraphInvocation
                .outputPath == "Projects/Application/Sources/Application.docc/Resources/modules-graph.png")
        }
    }

    @Suite("code-style-fix invocation")
    struct CodeStyleFix {
        @Test("no path argument fixes the default surface; given paths replace it")
        func paths() {
            // Given/When: no paths, then one.
            let defaults = CodeStyleFixInvocation.paths([])
            let given = CodeStyleFixInvocation.paths(["Projects/tools/Armador"])

            // Then: the default surface code-style-check verifies, or exactly the paths given.
            #expect(defaults == ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts", "tools"])
            #expect(given == ["Projects/tools/Armador"])
        }

        @Test("the header step's default surface is the one code-style-fix uses")
        func headerDefaults() {
            // Given/When/Then: code-style-headers with no path reads the same list.
            #expect(CodeStyleHeaders.defaultPaths == CodeStyleFixInvocation.defaultPaths)
        }

        @Test("without an app file SwiftFormat reads the shared settings, excludes build and scratch trees, caches nothing")
        func swiftFormatArguments() {
            // Given/When: the SwiftFormat argv for two paths in an app with no root .swift-format.
            let arguments = CodeStyleFixInvocation.swiftFormatArguments(paths: ["A", "B"], appConfigurationExists: false)

            // Then: the shared config, the paths, the exclusions, then no cache.
            #expect(arguments == [
                "--config",
                ".armador/swift-format",
                "A",
                "B",
                "--exclude",
                "Tuist/.build,**/Derived,tmp",
                "--cache",
                "ignore"
            ])
        }

        @Test("an app's own .swift-format is read after the shared settings, and only when it exists")
        func swiftFormatConfiguration() {
            // Given/When: the --config value with and without the app's root file.
            let withApp = CodeStyleFixInvocation.swiftFormatConfiguration(appFileExists: true)
            let withoutApp = CodeStyleFixInvocation.swiftFormatConfiguration(appFileExists: false)

            // Then: the shared file always comes first, the app's file second and only when it exists.
            #expect(withApp == ".armador/swift-format,.swift-format")
            #expect(withoutApp == ".armador/swift-format")
            #expect(withoutApp == SupportFiles.swiftFormatPath)
        }

        @Test("with an app file the SwiftFormat argv names both files, shared first")
        func swiftFormatArgumentsWithAppFile() {
            // Given/When: the SwiftFormat argv in an app whose root holds a .swift-format.
            let arguments = CodeStyleFixInvocation.swiftFormatArguments(paths: ["A"], appConfigurationExists: true)

            // Then: one --config naming the shared file, then the app's.
            #expect(arguments.prefix(2) == ["--config", ".armador/swift-format,.swift-format"])
            #expect(arguments.dropFirst(2) == ["A", "--exclude", "Tuist/.build,**/Derived,tmp", "--cache", "ignore"])
        }
    }
}
