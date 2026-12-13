//
//  CodeStyleHeaderLicenceTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The header's licence line, the migration from the header without one, and the manifests' module.
enum CodeStyleHeaderLicenceTests {
    @Suite("code-style-headers — the licence line")
    struct Licence {
        /// The opening of each licence's file and its SPDX identifier.
        static let samples: [(String, String)] = [
            ("MIT License\n\nCopyright (c) 2026 Example Owner\n\nPermission is hereby granted, free of charge, "
                + "to any person obtaining a copy\nof this software... The above copyright notice and this "
                + "permission notice shall be included in all\ncopies.", "MIT"),
            ("Copyright (c) 2026 Example Owner\n\nPermission is hereby granted, free of charge, to any person "
                + "obtaining a copy of this software. The above copyright notice and this permission notice "
                + "shall be included in all copies.", "MIT"),
            ("\n                                 Apache License\n                           Version 2.0, "
                + "January 2004\n", "Apache-2.0"),
            ("BSD 2-Clause License\n\nCopyright (c) 2026, Example Owner\n", "BSD-2-Clause"),
            ("Copyright (c) 2026, Example Owner\n\nRedistribution and use in source and binary forms, with or "
                + "without\nmodification, are permitted provided that the following conditions are met:\n",
                "BSD-2-Clause"),
            ("Copyright (c) 2026, Example Owner\n\nRedistribution and use in source and binary forms, with or "
                + "without modification, are permitted...\n3. Neither the name of the copyright holder nor the "
                + "names of its contributors may be used", "BSD-3-Clause"),
            ("BSD 3-Clause License\n", "BSD-3-Clause"),
            ("Mozilla Public License Version 2.0\n==================================\n", "MPL-2.0"),
            ("                    GNU GENERAL PUBLIC LICENSE\n                       Version 3, 29 June 2007\n",
             "GPL-3.0"),
            ("                   GNU LESSER GENERAL PUBLIC LICENSE\n                       Version 3, 29 June "
                + "2007\n\n  This version of the GNU Lesser General Public License incorporates\nthe terms and "
                + "conditions of version 3 of the GNU General Public\nLicense", "LGPL-3.0"),
            ("ISC License\n\nCopyright (c) 2026, Example Owner\n", "ISC"),
            ("Copyright (c) 2026, Example Owner\n\nPermission to use, copy, modify, and/or distribute this "
                + "software for any purpose with or without fee is hereby granted, provided that the above "
                + "copyright notice and this permission notice appear in all copies.", "ISC"),
            ("This is free and unencumbered software released into the public domain.\n", "Unlicense")
        ]

        @Test("each recognised licence gives its SPDX line naming the file", arguments: samples)
        func recognised(text: String, identifier: String) {
            // Given: a licence file's text.
            // When: the licence is read from it.
            let licence = CodeStyleLicence(fileName: "LICENSE", text: text)

            // Then: the licence is recognised, and the line names its identifier and the file.
            #expect(licence == .recognised(identifier: identifier, fileName: "LICENSE"))
            #expect(licence.line == "SPDX-License-Identifier: \(identifier) · see the LICENSE file")
        }

        @Test("a licence file armador does not recognise is named without an identifier")
        func unrecognised() {
            // Given: a licence of the owner's own wording, and a GPL of version 2.
            let custom = CodeStyleLicence(fileName: "LICENCE.md", text: "# Terms\n\nUse it with care.\n")
            let gplTwo = CodeStyleLicence(fileName: "COPYING",
                                          text: "GNU GENERAL PUBLIC LICENSE\nVersion 2, June 1991\n")

            // When/Then: both name their file and point at it.
            #expect(custom.line == "See the LICENCE.md file for the licence.")
            #expect(gplTwo == .unrecognised(fileName: "COPYING"))
        }

        @Test("no licence file gives all rights reserved")
        func noFile() {
            // Given/When: no licence file.
            let licence = CodeStyleLicence(fileName: nil, text: nil)

            // Then: the line reserves every right.
            #expect(licence == .none)
            #expect(licence.line == "All rights reserved.")
        }

        @Test("the licence file is the first of the fixed names, matched without regard to case")
        func fileName() {
            // Given/When/Then: a lowercase `license` counts, and LICENSE outranks LICENCE and COPYING.
            #expect(CodeStyleLicence.fileName(among: ["Package.swift", "license", "README.md"]) == "license")
            #expect(CodeStyleLicence.fileName(among: ["COPYING", "LICENCE", "LICENSE.md"]) == "LICENSE.md")
            #expect(CodeStyleLicence.fileName(among: ["README.md", "Sources"]) == nil)
        }

        @Test("the licence is read from the repository root")
        func readFromRoot() throws {
            // Given: a root holding an MIT licence file named in lowercase.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("licence-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: root) }
            try "MIT License\n".write(to: root.appendingPathComponent("license"), atomically: true, encoding: .utf8)

            // When/Then: it is found and recognised.
            #expect(CodeStyleLicence.read(root: root) == .recognised(identifier: "MIT", fileName: "license"))
        }

        @Test("a set notice overrides the licence line; an unset one follows the licence file")
        func override() throws {
            // Given: the same licence with and without a notice.
            let licence = CodeStyleLicence.recognised(identifier: "MIT", fileName: "LICENSE")
            let withNotice = try CodeStyleCopyright(owner: "Example Owner", notice: " Proprietary. ")
            let without = try CodeStyleCopyright(owner: "Example Owner", notice: "")

            // When/Then: the notice verbatim, else the licence's line.
            #expect(withNotice.licenceLine(for: licence) == "//  Proprietary.")
            #expect(without.licenceLine(for: licence) == "//  SPDX-License-Identifier: MIT · see the LICENSE file")
        }
    }

    @Suite("code-style-headers — migrating the header without a licence line")
    struct Migration {
        static let mit = CodeStyleLicence.recognised(identifier: "MIT", fileName: "LICENSE")
        static let mitLine = "SPDX-License-Identifier: MIT · see the LICENSE file"

        static let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                        copyright: CodeStyleHeadersTests.formatter.copyright,
                                                        appName: "Example",
                                                        licence: mit,
                                                        modulesDirectory: "Projects")

        @Test("an old header, with or without a notice, becomes the new one keeping its year and the body",
              arguments: [Optional("All rights reserved."), nil])
        func oldToNew(notice: String?) {
            // Given: a file with the old header dated 2024 and a note under it.
            let contents = CodeStyleHeadersTests.oldHeader("A.swift", "Kit", 2024, notice: notice)
                + "\n// A note.\nstruct A {}\n"

            // When: it is formatted.
            let formatted = Self.formatter.formattedContents(relativePath: "Projects/Kit/Sources/A.swift",
                                                             contents: contents)

            // Then: the new header, still dated 2024, then the note and the body.
            #expect(formatted == CodeStyleHeadersTests.header("A.swift", "Kit", 2024, licenceLine: Self.mitLine)
                + "\n// A note.\nstruct A {}\n")
        }

        @Test("a file already in the new shape is left byte-identical")
        func newStaysIdentical() {
            // Given: a file with the new header and a body.
            let contents = CodeStyleHeadersTests.header("B.swift", "Kit", 2025, licenceLine: Self.mitLine)
                + "\nstruct B {}\n"

            // When/Then: formatting changes nothing.
            #expect(Self.formatter.formattedContents(relativePath: "Projects/Kit/Sources/B.swift", contents: contents)
                == contents)
        }

        /// Files in each shape a first run starts from.
        static let firstRunInputs: [String] = [
            CodeStyleHeadersTests.oldHeader("C.swift", "Kit", 2023) + "\nstruct C {}\n",
            CodeStyleHeadersTests.oldHeader("C.swift", "Kit", 2023, notice: nil) + "struct C {}\n",
            "struct C {}",
            "//\n//  C.swift\n//  Kit\n//\n//  Created by Someone on 3/4/24.\n//\n\nstruct C {}\n"
        ]

        @Test("a second run changes nothing, from an old header, a bare file or an Xcode one",
              arguments: firstRunInputs)
        func idempotent(contents: String) {
            // Given: a file once formatted.
            let path = "Projects/Kit/Sources/C.swift"
            let once = Self.formatter.formattedContents(relativePath: path, contents: contents)

            // When: it is formatted again.
            let twice = Self.formatter.formattedContents(relativePath: path, contents: once)

            // Then: nothing changes.
            #expect(twice == once)
        }

        @Test("a header with another licence line is rewritten to the current one, keeping its year")
        func otherLicenceLine() {
            // Given: a new-shape header naming the old no-licence line.
            let contents = CodeStyleHeadersTests.header("D.swift", "Kit", 2022) + "\nstruct D {}\n"

            // When: formatted in a repository that now has an MIT licence.
            let formatted = Self.formatter.formattedContents(relativePath: "Projects/Kit/Sources/D.swift",
                                                             contents: contents)

            // Then: the line follows the licence and the year stays.
            #expect(formatted == CodeStyleHeadersTests.header("D.swift", "Kit", 2022, licenceLine: Self.mitLine)
                + "\nstruct D {}\n")
        }

        @Test("an app name with spaces is written as it is; a long line is not wrapped")
        func appNameWithSpaces() {
            // Given: an app named with spaces, and a module name long enough to pass 110 columns.
            let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                     copyright: CodeStyleHeadersTests.copyright(owner: "Example Owner"),
                                                     appName: "My Example App",
                                                     modulesDirectory: "Projects")
            let module = String(repeating: "Long", count: 30)

            // When: a bare file of each is formatted.
            let short = formatter.formattedContents(relativePath: "Projects/Kit/Sources/E.swift", contents: "")
            let long = formatter.formattedContents(relativePath: "Projects/\(module)/Sources/E.swift", contents: "")

            // Then: the second line carries the name with its spaces, on one line however long.
            #expect(short.components(separatedBy: "\n")[2] == "//  My Example App · Kit")
            #expect(long.components(separatedBy: "\n")[2] == "//  My Example App · \(module)")
        }
    }

    @Suite("code-style-headers — the manifests' module")
    struct Manifests {
        /// `Tuist/` at the root, `Workspace.swift` in `Apps`, and the projects in `Apps/Example` and `Apps/Kit`.
        static let oneLevelDown = TuistManifestPaths(tuistDirectory: "Apps",
                                                     tuistFolder: "Tuist",
                                                     projectDirectories: ["Apps/Example", "Apps/Kit"],
                                                     hasWorkspace: true)

        @Test("a manifest's second line is the app's name and Manifests")
        func manifestSecondLine() {
            // Given: a formatter for that layout.
            let formatter = CodeStyleHeaderFormatter(currentYear: 2031,
                                                     copyright: CodeStyleHeadersTests.copyright(owner: "Example Owner"),
                                                     appName: "Example",
                                                     manifests: Self.oneLevelDown,
                                                     modulesDirectory: "Projects")

            // When: the workspace manifest is formatted.
            let formatted = formatter.formattedContents(relativePath: "Apps/Workspace.swift", contents: "")

            // Then: the module is Manifests.
            #expect(formatted.components(separatedBy: "\n")[2] == "//  Example · Manifests")
        }

        @Test("with manifests one level down, each one is in the Manifests module and app code is not",
              arguments: [
                  ("Apps/Workspace.swift", "Manifests"),
                  ("Apps/Example/Project.swift", "Manifests"),
                  ("Apps/Kit/Project.swift", "Manifests"),
                  ("Apps/Kit/Package.swift", "Manifests"),
                  ("Tuist.swift", "Manifests"),
                  ("Tuist/ProjectDescriptionHelpers/Module.swift", "Manifests"),
                  ("Apps/Example/Sources/App.swift", "Example"),
                  ("Apps/Example/Helper.swift", "Example"),
                  ("Projects/Kit/Sources/Kit.swift", "Kit")
              ])
        func oneLevelDownModule(path: String, module: String) {
            // Given/When/Then: the located manifests, whatever their folder, are Manifests.
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: path,
                                                        appName: "Example",
                                                        modulesDirectory: "Projects",
                                                        manifests: Self.oneLevelDown) == module)
        }

        @Test("a project manifest inside a module's folder keeps that module's name")
        func manifestInsideModule() {
            // Given: a workspace whose second project is a module under the modules folder.
            let manifests = TuistManifestPaths(tuistDirectory: "",
                                               tuistFolder: "Tuist",
                                               projectDirectories: ["", "Projects/Kit"],
                                               hasWorkspace: true)

            // When/Then: the module's manifest is the module's, the root ones are Manifests.
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: "Projects/Kit/Project.swift",
                                                        appName: "Example",
                                                        modulesDirectory: "Projects",
                                                        manifests: manifests) == "Kit")
            #expect(CodeStyleHeaderFormatter.moduleName(relativePath: "Workspace.swift",
                                                        appName: "Example",
                                                        modulesDirectory: "Projects",
                                                        manifests: manifests)
                    == "Manifests")
        }
    }
}
