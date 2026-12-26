//
//  SwiftPackageRepositoryTests+CodeStyle.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension SwiftPackageRepositoryTests {
    @Suite("headers, categories and code style in a package")
    struct CodeStyle {
        @Test("a file's module is its target's; Package.swift is a manifest; anything else the app's",
              arguments: [
                  ("Sources/ToolCore/X.swift", "ToolCore"),
                  ("Tests/ToolCoreTests/Sub/X.swift", "ToolCoreTests"),
                  ("Support/Bundle.swift", "ToolSupport"),
                  ("Package.swift", "Manifests"),
                  ("Scripts/x.swift", "Tool")
              ])
        func module(path: String, module: String) {
            // Given/When/Then: the module follows the target folders.
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: path,
                                                        appName: "Tool",
                                                        package: SwiftPackageRepositoryTests.package) == module)
        }

        @Test("the second line names the app once when the module is the app itself")
        func secondLine() throws {
            // Given: a formatter for the package, whose executable target has the app's name.
            let formatter = try CodeStyleHeaderFormatter(currentYear: 2031,
                                                         copyright: CodeStyleCopyright(owner: "Example Owner", notice: nil),
                                                         appName: "Tool",
                                                         package: SwiftPackageRepositoryTests.package)

            // When: a file of that target and one of a library are formatted.
            let top = formatter.formattedContents(relativePath: "Sources/Tool/main.swift", contents: "print(1)\n")
            let library = formatter.formattedContents(relativePath: "Sources/ToolCore/A.swift", contents: "let a = 1\n")

            // Then: `Tool`, not `Tool · Tool`; and `Tool · ToolCore`.
            #expect(top.components(separatedBy: "\n")[2] == "//  Tool")
            #expect(library.components(separatedBy: "\n")[2] == "//  Tool · ToolCore")
        }

        @Test("in a Tuist app, a file at the top level also names the app once")
        func tuistTopLevel() {
            // Given/When/Then: the module equal to the app's name collapses; another module does not.
            #expect(CodeStyleHeaderFormatter.appAndModule(appName: "Example", module: "Example") == "Example")
            #expect(CodeStyleHeaderFormatter.appAndModule(appName: "Example", module: "Kit") == "Example · Kit")
        }

        @Test("test targets are tests, other targets production, the rest tooling",
              arguments: [
                  ("Sources/ToolCore/X.swift", SwiftFileCategory.production),
                  ("Support/Bundle.swift", .production),
                  ("Tests/ToolCoreTests/X.swift", .tests),
                  ("Package.swift", .tooling),
                  ("Scripts/x.swift", .tooling)
              ])
        func category(path: String, category: SwiftFileCategory) {
            // Given/When/Then: the bucket follows the target's kind.
            #expect(SwiftFileCategory.classify(path: path, package: SwiftPackageRepositoryTests.package) == category)
        }

        @Test("the line split totals by the package's targets")
        func split() {
            // Given: one file in each bucket.
            let entries = [("Sources/Tool/main.swift", 10), ("Tests/ToolCoreTests/A.swift", 20), ("Package.swift", 5)]

            // When: they are aggregated for the package.
            let totals = CodeSplit.aggregate(entries.map { (path: $0.0, lines: $0.1) },
                                             package: SwiftPackageRepositoryTests.package)

            // Then: one file per bucket, with its lines.
            #expect(totals[.production] == CodeSplit(files: 1, lines: 10))
            #expect(totals[.tests] == CodeSplit(files: 1, lines: 20))
            #expect(totals[.tooling] == CodeSplit(files: 1, lines: 5))
        }

        @Test("SwiftFormat in a package reads the shared settings and excludes the root .build; dump-package reads the root")
        func invocations() {
            // Given/When: the formatter's argv with and without a root .swift-format.
            let paths = ["Sources/Tool", "Package.swift"]
            let withOwnFile = CodeStyleFixInvocation.packageSwiftFormatArguments(paths: paths, appConfigurationExists: true)
            let sharedOnly = CodeStyleFixInvocation.packageSwiftFormatArguments(paths: paths, appConfigurationExists: false)

            // Then: the shared settings first, the package's own after them only when present; the paths,
            // the root .build left out, no cache; and dump-package reads the root.
            let rest = paths + ["--exclude", ".build,**/Derived,tmp", "--cache", "ignore"]
            #expect(withOwnFile == ["--config", ".armador/swift-format,.swift-format"] + rest)
            #expect(sharedOnly == ["--config", ".armador/swift-format"] + rest)
            #expect(GenerateInvocation.dumpPackageArguments(root: "/repo")
                == ["package", "--package-path", "/repo", "dump-package"])
        }
    }

    @Suite("the guard")
    struct Guard {
        @Test("a command that needs an app stops in a package with one line", arguments: [
            "archive",
            "test",
            "build",
            "manifest-check",
            "sim-ensure",
            "sim-erase",
            "sim-reset",
            "crashes"
        ])
        func stops(command: String) {
            // Given/When: the command in a Swift package.
            let line = SwiftPackageGuard.stopLine(command: command, kind: .swiftPackage)

            // Then: the line names the command and the repository's kind.
            #expect(line == "✗ \(command) needs an app built with Tuist (a scheme, a simulator, an archive or "
                + "Tuist itself); this repository is a Swift package.")
        }

        @Test("a command a package serves runs", arguments: [
            "generate",
            "code-style-check",
            "code-style-headers",
            "code-style-fix",
            "measures",
            "machine",
            "support-write",
            "support-check",
            "markdown-check",
            "roadmap",
            "config",
            "version"
        ])
        func runs(command: String) {
            // Given/When/Then: no line in a package.
            #expect(SwiftPackageGuard.stopLine(command: command, kind: .swiftPackage) == nil)
        }

        @Test("in a Tuist app or a repository of no kind, nothing stops")
        func otherKinds() {
            // Given/When/Then: the guard speaks only for a Swift package.
            #expect(SwiftPackageGuard.stopLine(command: "archive", kind: .tuistApp) == nil)
            #expect(SwiftPackageGuard.stopLine(command: "archive", kind: nil) == nil)
        }
    }
}
