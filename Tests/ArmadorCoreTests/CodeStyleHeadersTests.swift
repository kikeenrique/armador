//
//  CodeStyleHeadersTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `code-style-headers`: the header it writes, the files it reads, and check versus fix.
enum CodeStyleHeadersTests {
    @Suite("code-style-headers — the header")
    struct Formatter {
        @Test("a file already carrying its header is unchanged")
        func unchanged() {
            // Given: a file with the canonical header and a body.
            let contents = CodeStyleHeadersTests.header("A.swift", "Tools", 2026) + "\nstruct A {}\n"

            // When/Then: formatting changes nothing.
            #expect(CodeStyleHeadersTests.formatter.formattedContents(relativePath: "Projects/tools/X/A.swift",
                                                                      contents: contents) == contents)
        }

        @Test("a file without a header gets one dated the current year")
        func missingHeader() {
            // Given/When: a bare body.
            let formatted = CodeStyleHeadersTests.formatter.formattedContents(relativePath: "Projects/Kit/Sources/B.swift",
                                                                              contents: "struct B {}")

            // Then: the header, a blank line, the body, one trailing newline.
            #expect(formatted == CodeStyleHeadersTests.header("B.swift", "Kit", 2031) + "\nstruct B {}\n")
        }

        @Test("an Xcode header is replaced, its Created-by year kept and notes below it kept")
        func xcodeHeader() {
            // Given: a CRLF file with an Xcode template header dated 3/4/24 and a note under it.
            let contents = "//\r\n//  Old.swift\r\n//  Whatever\r\n//\r\n//  Created by Someone on 3/4/24.\r\n//\r\n\r\n" +
                "// A note.\r\nstruct C {}\r\n"

            // When: it is formatted as a manifest file.
            let formatted = CodeStyleHeadersTests.formatter.formattedContents(relativePath: "Tuist/C.swift",
                                                                              contents: contents)

            // Then: LF endings, the manifest header dated 2024, the note and the body.
            #expect(formatted == CodeStyleHeadersTests.header("C.swift", "Manifests", 2024) + "\n// A note.\nstruct C {}\n")
        }

        @Test("a shebang and leading swiftlint directives stay above the header")
        func prefix() {
            // Given: a script with a shebang, a directive and a stale header.
            let contents = "#!/usr/bin/env swift\n\n// swiftlint:disable all\n\n" +
                CodeStyleHeadersTests.header("old.swift", "Scripts", 2025) + "\nprint(1)\n"

            // When: it is formatted as a script.
            let formatted = CodeStyleHeadersTests.formatter.formattedContents(relativePath: "scripts/d.swift",
                                                                              contents: contents)

            // Then: the prefix lines, a blank line, the fresh header keeping 2025, the body.
            #expect(formatted == "#!/usr/bin/env swift\n// swiftlint:disable all\n\n" +
                CodeStyleHeadersTests.header("d.swift", "Scripts", 2025) + "\nprint(1)\n")
        }

        @Test("the module comes from the path",
              arguments: [
                  ("Projects/DesignSystem/Sources/X.swift", "DesignSystem"),
                  ("Projects/tools/Armador/Sources/X.swift", "Tools"),
                  ("scripts/x.swift", "Scripts"),
                  ("Tuist/ProjectDescriptionHelpers/X.swift", "Manifests"),
                  ("Project.swift", "Manifests"),
                  ("Tuist.swift", "Manifests"),
                  ("Other/X.swift", "ExampleApp")
              ])
        func moduleName(path: String, module: String) {
            // Given/When/Then: each repository area maps to its module name.
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: path) == module)
        }
    }

    @Suite("code-style-headers — the copyright owner and notice")
    struct Copyright {
        @Test("an unset, empty or whitespace-only owner stops the header commands", arguments: [nil, "", "  \t"])
        func missingOwner(value: String?) {
            // Given: no organizationName and no usable COPYRIGHT_OWNER, though a notice is set.
            var environment = ["COPYRIGHT_NOTICE": "Some notice."]
            environment["COPYRIGHT_OWNER"] = value

            // When/Then: no copyright can be built, so no formatter can write or accept a header.
            #expect(throws: CodeStyleHeaderError.missingOwner) {
                try CodeStyleCopyright.resolve(organizationName: value, environment: environment)
            }
        }

        @Test("COPYRIGHT_OWNER wins over the app's table, which wins over organizationName, then [general]")
        func ownerPrecedence() throws {
            // Given: a file with both tables, and an app whose manifest names its organisation.
            let full = try DeveloperConfigFile(text: """
            [general]
            copyright_owner = "General Owner"
            [app.Example]
            copyright_owner = "App Owner"
            """)
            let generalOnly = try DeveloperConfigFile(text: "[general]\ncopyright_owner = \"General Owner\"\n")

            // When: resolved with each source removed in turn.
            let fromVariable = try CodeStyleCopyright.resolve(organizationName: "App Org",
                                                              environment: ["COPYRIGHT_OWNER": "Variable Owner"],
                                                              file: full,
                                                              app: "Example")
            let fromAppTable = try CodeStyleCopyright.resolve(organizationName: "App Org",
                                                              environment: [:],
                                                              file: full,
                                                              app: "Example")
            let fromManifest = try CodeStyleCopyright.resolve(organizationName: "App Org",
                                                              environment: [:],
                                                              file: generalOnly,
                                                              app: "Example")
            let fromGeneral = try CodeStyleCopyright.resolve(organizationName: " ",
                                                             environment: [:],
                                                             file: full,
                                                             app: "Other")

            // Then: the variable, the app's table, the manifest, then [general].
            #expect(fromVariable.owner == "Variable Owner")
            #expect(fromAppTable.owner == "App Owner")
            #expect(fromManifest.owner == "App Org")
            #expect(fromGeneral.owner == "General Owner")
        }

        @Test("the notice comes from COPYRIGHT_NOTICE, the app's table, then [general]")
        func noticePrecedence() throws {
            // Given: a file with a notice in each table.
            let file = try DeveloperConfigFile(text: """
            [general]
            copyright_owner = "Owner"
            copyright_notice = "General notice."
            [app.Example]
            copyright_notice = "App notice."
            """)

            // When: resolved with the variable, for the app, and for another app.
            let fromVariable = try CodeStyleCopyright.resolve(organizationName: nil,
                                                              environment: ["COPYRIGHT_NOTICE": "Variable notice."],
                                                              file: file,
                                                              app: "Example")
            let fromApp = try CodeStyleCopyright.resolve(organizationName: nil,
                                                         environment: [:],
                                                         file: file,
                                                         app: "Example")
            let fromGeneral = try CodeStyleCopyright.resolve(organizationName: nil,
                                                             environment: [:],
                                                             file: file,
                                                             app: "Other")

            // Then: each source in its order.
            #expect(fromVariable.notice == "Variable notice.")
            #expect(fromApp.notice == "App notice.")
            #expect(fromGeneral.notice == "General notice.")
        }

        @Test("the missing-owner message names the three places the owner comes from")
        func missingOwnerMessage() {
            // Given/When: the error's line.
            let message = CodeStyleHeaderError.missingOwner.message

            // Then: it names the armador file, the manifest's organizationName and the variable.
            #expect(message.hasPrefix("No copyright owner"))
            #expect(message.contains("~/.config/armador/config.toml"))
            #expect(message.contains("organizationName") && message.contains("COPYRIGHT_OWNER"))
        }

        @Test("an owner alone gives the copyright line without a notice; a blank notice is unset")
        func ownerAlone() throws {
            // Given: only the owner; a blank COPYRIGHT_NOTICE counts as unset.
            let unset = try CodeStyleCopyright.resolve(organizationName: " Example Owner ", environment: [:])
            let blank = try CodeStyleCopyright.resolve(organizationName: nil,
                                                       environment: [
                                                           "COPYRIGHT_OWNER": "Example Owner",
                                                           "COPYRIGHT_NOTICE": " "
                                                       ])

            // When/Then: the line names the year and the owner alone, and neither carries a notice.
            #expect(unset.line(year: 2026) == "//  Copyright © 2026 Example Owner")
            #expect(unset.notice == nil)
            #expect(blank == unset)
        }

        @Test("a notice replaces the licence line verbatim, whatever the licence file says")
        func customOwnerAndNotice() throws {
            // Given: a formatter for another owner with its own notice, in a repository with an MIT licence.
            let copyright = try CodeStyleCopyright.resolve(organizationName: "Example Studio",
                                                           environment: ["COPYRIGHT_NOTICE": "Licensed under MIT."])
            let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                     copyright: copyright,
                                                     appName: "Example",
                                                     licence: .recognised(identifier: "MIT", fileName: "LICENSE"),
                                                     modulesDirectory: "Projects")

            // When: a bare file is formatted.
            let formatted = formatter.formattedContents(relativePath: "Projects/Kit/Sources/E.swift",
                                                        contents: "struct E {}\n")

            // Then: the copyright line names the owner, and the notice stands in for the licence line.
            #expect(formatted == "//\n//  E.swift\n//  Example · Kit\n//\n//  Copyright © 2031 Example Studio\n"
                + "//  Licensed under MIT.\n//\n\nstruct E {}\n")
        }

        @Test("a header naming another owner is a mismatch, its year kept when fixed")
        func otherOwnerIsStale() {
            // Given: a file whose header names the fixture owner, and a formatter for a custom owner.
            let contents = CodeStyleHeadersTests.header("F.swift", "Kit", 2025) + "\nstruct F {}\n"
            let studio = CodeStyleHeadersTests.copyright(owner: "Example Studio")
            let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                     copyright: studio,
                                                     appName: CodeStyleHeadersTests.app,
                                                     modulesDirectory: "Projects")

            // When: it is formatted.
            let formatted = formatter.formattedContents(relativePath: "Projects/Kit/Sources/F.swift", contents: contents)

            // Then: the owner is replaced and the year stays.
            #expect(formatted == "//\n//  F.swift\n//  Example · Kit\n//\n//  Copyright © 2025 Example Studio\n"
                + "//  All rights reserved.\n//\n\nstruct F {}\n")
        }

        @Test("an owner that ends in a period keeps it, and nothing follows it on the line")
        func ownerEndingInPeriod() throws {
            // Given: an owner whose name closes with a period.
            let copyright = try CodeStyleCopyright(owner: "Example Inc.")

            // When: the line is built.
            let line = copyright.line(year: 2031)

            // Then: the owner's own period ends the line.
            #expect(line == "//  Copyright © 2031 Example Inc.")
        }
    }

    @Suite("code-style-headers — arguments, check and fix")
    struct Run {
        @Test("the first --check or --fix is the mode, the rest are paths, none means the default surface")
        func parse() throws {
            // Given/When: a mode with paths, a mode alone, and no mode.
            let withPaths = try CodeStyleHeaders.parse(["A", "--fix", "B"])
            let alone = try CodeStyleHeaders.parse(["--check"])

            // Then: the mode and the paths; the defaults; a usage error.
            #expect(withPaths.mode == .fix)
            #expect(withPaths.paths == ["A", "B"])
            #expect(alone.mode == .check)
            #expect(alone.paths == ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts"])
            #expect(throws: CodeStyleHeaderError.missingMode) {
                try CodeStyleHeaders.parse(["A"])
            }
            #expect(CodeStyleHeaderError.missingMode.message == "Usage: armador code-style-headers --fix|--check [paths...]")
        }

        @Test("a checkout under a directory named tmp is still checked; only tmp below the root is skipped")
        func excludedNamesCountBelowTheRootOnly() throws {
            // Given: a root that itself sits under a `tmp` directory, with one stale file in its
            // sources and one in its own `tmp`.
            let base = FileManager.default.temporaryDirectory.appendingPathComponent("headers-\(UUID().uuidString)")
            let root = base.appendingPathComponent("tmp/checkout")
            let sources = root.appendingPathComponent("Projects/Kit/Sources")
            try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
            try FileManager.default.createDirectory(at: root.appendingPathComponent("tmp"), withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: base) }
            try "struct Stale {}\n".write(to: sources.appendingPathComponent("Stale.swift"), atomically: true, encoding: .utf8)
            try "struct Scratch {}\n".write(
                to: root.appendingPathComponent("tmp/Scratch.swift"),
                atomically: true,
                encoding: .utf8
            )

            // When: the whole root is checked.
            let checked = try CodeStyleHeaders.run(mode: .check,
                                                   paths: ["."],
                                                   root: root,
                                                   formatter: CodeStyleHeadersTests.formatter)

            // Then: the source file is listed and the root's own scratch file is not.
            #expect(checked == ["Projects/Kit/Sources/Stale.swift"])
        }

        @Test("--check lists the stale files and writes nothing; --fix rewrites them; excluded trees are skipped")
        func checkThenFix() throws {
            // Given: a root with one good file, one stale file, and a stale file under a Derived directory.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("headers-\(UUID().uuidString)")
            let sources = root.appendingPathComponent("Projects/Kit/Sources")
            try FileManager.default.createDirectory(at: sources.appendingPathComponent("Derived"),
                                                    withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            let good = CodeStyleHeadersTests.header("Good.swift", "Kit", 2026) + "\nstruct Good {}\n"
            try good.write(to: sources.appendingPathComponent("Good.swift"), atomically: true, encoding: .utf8)
            try "struct Stale {}\n".write(to: sources.appendingPathComponent("Stale.swift"), atomically: true, encoding: .utf8)
            try "struct Gen {}\n".write(
                to: sources.appendingPathComponent("Derived/Gen.swift"),
                atomically: true,
                encoding: .utf8
            )

            // When: the tree is checked, then fixed, then checked again.
            let formatter = CodeStyleHeadersTests.formatter
            let checked = try CodeStyleHeaders.run(mode: .check, paths: ["Projects"], root: root, formatter: formatter)
            let staleAfterCheck = try String(contentsOf: sources.appendingPathComponent("Stale.swift"), encoding: .utf8)
            _ = try CodeStyleHeaders.run(mode: .fix, paths: ["Projects"], root: root, formatter: formatter)
            let rechecked = try CodeStyleHeaders.run(mode: .check, paths: ["Projects"], root: root, formatter: formatter)

            // Then: only the stale file is listed, untouched by the check, and clean after the fix.
            #expect(checked == ["Projects/Kit/Sources/Stale.swift"])
            #expect(staleAfterCheck == "struct Stale {}\n")
            #expect(rechecked.isEmpty)
            #expect(try String(contentsOf: sources.appendingPathComponent("Derived/Gen.swift"), encoding: .utf8) ==
                "struct Gen {}\n")
        }

        @Test("a missing path is an error naming it")
        func missingPath() {
            // Given/When/Then: a path that does not exist under the root.
            let root = FileManager.default.temporaryDirectory
            #expect(throws: CodeStyleHeaderError.missingPath("no-such-\(0)")) {
                try CodeStyleHeaders.swiftFiles(in: ["no-such-\(0)"], root: root)
            }
            #expect(CodeStyleHeaderError.missingPath("x").message == "Path does not exist: x")
        }

        @Test("the mismatch block names each file and the fix command")
        func failureLines() {
            // Given/When: two stale files.
            let lines = CodeStyleHeaders.failureLines(mismatches: ["a.swift", "b.swift"])

            // Then: the heading, one indented line each, the advice.
            #expect(lines == [
                "Code style headers need updating:",
                "  - a.swift",
                "  - b.swift",
                "Run `mise run code-style-fix` to update them."
            ])
        }
    }

    /// The owner the fixtures' headers name, passed explicitly so no test reads the process environment.
    static let owner = "Example Owner"

    /// The app the fixtures' headers name.
    static let app = "Example"

    /// A formatter for the fixture owner and app, in a repository with no licence file.
    static let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                    copyright: copyright(owner: owner),
                                                    appName: app,
                                                    modulesDirectory: "Projects")

    /// A copyright for fixture values, which are never blank.
    static func copyright(owner: String, notice: String? = nil) -> CodeStyleCopyright {
        guard let copyright = try? CodeStyleCopyright(owner: owner, notice: notice) else {
            preconditionFailure("fixture owner must not be blank")
        }
        return copyright
    }

    /// The canonical header for `name` in `module` of `app`, dated `year`, with `licenceLine`.
    static func header(_ name: String,
                       _ module: String,
                       _ year: Int,
                       app: String = app,
                       licenceLine: String = CodeStyleLicence.noFileLine) -> String {
        let second = module == app ? app : "\(app) · \(module)"
        return "//\n//  \(name)\n//  \(second)\n//\n//  Copyright © \(year) \(owner)\n//  \(licenceLine)\n//\n"
    }

    /// The header armador wrote before the licence line, with the notice (`nil`: none) after the owner.
    static func oldHeader(_ name: String, _ module: String, _ year: Int, notice: String? = "All rights reserved.")
        -> String {
        let copyrightLine = notice.map { "Copyright © \(year) \(owner). \($0)" } ?? "Copyright © \(year) \(owner)."
        return "//\n//  \(name)\n//  \(module)\n//\n//  \(copyrightLine)\n//\n"
    }
}
