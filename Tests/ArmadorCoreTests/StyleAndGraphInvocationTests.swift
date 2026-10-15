//
//  StyleAndGraphInvocationTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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

            // Then: the shell task's flags, plus the project path tuist reads.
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

            // Then: the shell task's default list, or exactly the paths given.
            #expect(defaults == ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts"])
            #expect(given == ["Projects/tools/Armador"])
        }

        @Test("the header step runs the header script with --fix over the paths")
        func headerArguments() {
            // Given/When: the header argv for two paths.
            let arguments = CodeStyleFixInvocation.headerArguments(paths: ["A", "B"])

            // Then: the script, the fix mode, the paths.
            #expect(arguments == ["scripts/code-style-headers.swift", "--fix", "A", "B"])
        }

        @Test("the SwiftFormat step reads .swift-format, excludes the build and scratch trees, and caches nothing")
        func swiftFormatArguments() {
            // Given/When: the SwiftFormat argv for two paths.
            let arguments = CodeStyleFixInvocation.swiftFormatArguments(paths: ["A", "B"])

            // Then: the shell task's argv, in its order.
            #expect(arguments == [
                "--config",
                ".swift-format",
                "A",
                "B",
                "--exclude",
                "Tuist/.build,Derived,tmp",
                "--cache",
                "ignore"
            ])
        }

        @Test("SDKROOT is the variable cleared before the children start")
        func clearedVariable() {
            // Given/When/Then: the shell task's `unset SDKROOT`.
            #expect(CodeStyleFixInvocation.clearedVariable == "SDKROOT")
        }
    }
}
