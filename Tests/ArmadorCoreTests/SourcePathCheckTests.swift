//
//  SourcePathCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("swiftlint-config-check — the app's own code stays inside the linted paths")
struct SourcePathCheckTests {
    static let check = SourcePathCheck(
        sourceFolders: ["Modules/Alpha/Sources", "Modules/Beta/Sources", "Modules/Alpha/Sources"],
        swiftFiles: [
            "Modules/Alpha/Sources/A.swift",
            "Modules/Alpha/Sources/Deep/B.swift",
            "Modules/Alpha/Sources/Derived/G.swift",
            "Modules/Beta/Sources/C.swift",
            "Vendor/Kit/K.swift"
        ]
    )

    static func refused(included: [String] = [], excluded: [String] = []) -> [String] {
        check.report(configName: ".swiftlint.yml", included: included, excluded: excluded).refused
    }

    @Test("paths that reach every own source and leave out other folders are listed, not refused")
    func allowed() {
        // Given/When: the modules folder read, with vendored code, build output and generated code left out.
        let report = Self.check.report(configName: ".swiftlint.yml",
                                       included: ["Modules"],
                                       excluded: ["Vendor", "build", "**/Derived"])

        // Then: one line says what is read and what is not.
        #expect(report == SharedSettingsReport(allowed: [
            ".swiftlint.yml reads: Modules; leaves out: Vendor, build, **/Derived"
        ]))
        #expect(Self.check.report(configName: ".swiftlint.yml", included: [], excluded: []) == SharedSettingsReport())
    }

    @Test("an excluded entry that covers own code is refused, as a folder, a parent, a file or a glob",
          arguments: [
              "Modules",
              "Modules/Beta/",
              "./Modules/Alpha/Sources/Deep",
              "Modules/Alpha/Sources/A.swift",
              "**/Deep",
              "Modules/*/Sources",
              "."
          ])
    func excludedOwnCode(entry: String) {
        // Given/When/Then: at least one line names the entry.
        #expect(Self.refused(excluded: [entry]).first?.contains("excluded '\(entry)' leaves out") == true)
    }

    @Test("a refused entry's line counts the files, names the folder and one file")
    func excludedLine() {
        #expect(Self.refused(excluded: ["Modules/Beta"]) == [
            ".swiftlint.yml: excluded 'Modules/Beta' leaves out 1 of the app's own Swift file(s) in Modules/Beta/Sources, " +
                "Modules/Beta/Sources/C.swift among them; the shared file leaves out nothing — remove the entry"
        ])
    }

    @Test("an included list that misses a source folder, or a part of one, is refused")
    func includedMisses() {
        // Given/When: a list without one module, and one with a part of a module.
        let module = Self.refused(included: ["Modules/Alpha"])
        let part = Self.refused(included: ["Modules/Alpha/Sources/Deep", "Modules/Beta"])

        // Then: each names the folder it misses.
        #expect(module.count == 1 && module[0].contains("in Modules/Beta/Sources"))
        #expect(part.count == 1 && part[0].contains("misses 1 of the app's own Swift file(s) in Modules/Alpha/Sources"))
    }

    @Test("an entry that cannot be compared with a repository path is refused, never skipped",
          arguments: ["../Other", "/opt/code", "${FOLDER}", "Modules/{Alpha,Beta}", "Modules/[AB]*"])
    func unreadable(entry: String) {
        #expect(Self.refused(excluded: [entry]).first?.contains("cannot be compared") == true)
    }

    @Test("a name matches whole path components, and a config one folder down reads its paths from there")
    func patterns() throws {
        // Given: a plain entry, and one relative to a folder.
        let plain = try #require(SourcePathPattern("Mod"))
        let nested = try #require(SourcePathPattern("Beta", relativeTo: "Modules"))

        // When/Then: a longer name is another folder; the nested entry is the module.
        #expect(!plain.covers("Modules/Beta/Sources/C.swift"))
        #expect(nested.covers("Modules/Beta/Sources/C.swift"))
        #expect(!nested.covers("Beta/C.swift"))
    }

    @Test("a nested package adds its Sources and Tests to the folders the facts hold")
    func sourceFolders() {
        // Given: facts holding a Tuist target and a package's target.
        let target = GatheredTarget(name: "Alpha", product: "framework", sourceFolders: ["Modules/Alpha/Sources"])
        let packageTarget = GatheredPackageTarget(name: "Core", type: "regular", path: "Sources/Core")
        let facts = GatheredFacts(armadorVersion: "0",
                                  stamp: GeneratedFactsStamp(inputs: [], miseInputs: [], tuistDigest: "", miseDigest: ""),
                                  tuistDirectory: "",
                                  workspaceName: nil,
                                  workspaceSchemes: [],
                                  projects: [GatheredProject(name: "App", path: "", targets: [target])],
                                  organizationName: nil,
                                  fileHeaderTemplate: nil,
                                  fileHeaderTemplateFile: nil,
                                  compatibleXcodeVersions: nil,
                                  defaultScheme: "Core",
                                  tasks: [],
                                  taskFiles: [],
                                  kind: .swiftPackage,
                                  package: GatheredPackage(name: "Core", targets: [packageTarget], products: []))

        // When/Then: the targets' folders, then the nested package's two.
        #expect(SourcePathCheck.sourceFolders(facts: facts, nestedPackages: ["Kit"])
            == ["Modules/Alpha/Sources", "Sources/Core", "Kit/Sources", "Kit/Tests"])
    }
}
