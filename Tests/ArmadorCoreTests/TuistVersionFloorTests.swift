//
//  TuistVersionFloorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("The lowest supported Tuist and generate's install step")
struct TuistVersionFloorTests {
    @Test("Versions compare by their dotted numbers, suffixes ignored", arguments: [
        ("4.217.0", true), ("4.217.1", true), ("4.300", true), ("5.0.0", true), ("4.217.0-canary.5", true),
        ("4.217", true), ("4.216.9", false), ("4.213.0", false), ("3.99.99", false), ("4.213.0+build", false),
        ("unknown", false), ("", false)
    ])
    func comparison(found: String, supported: Bool) {
        // Given / When / Then: each version against the floor.
        #expect(TuistVersionFloor.isSupported(found) == supported)
    }

    @Test("The version is the last line of `tuist version` that starts with a digit")
    func versionFromOutput() {
        // Given / When / Then: plain, with a notice before it, and with none.
        #expect(TuistVersionFloor.version(fromOutput: "4.217.0\n") == "4.217.0")
        #expect(TuistVersionFloor.version(fromOutput: "A new version is available\n 4.213.0 \n") == "4.213.0")
        #expect(TuistVersionFloor.version(fromOutput: "command not found") == nil)
    }

    @Test("machine fails the check below the floor, naming both versions and where to pin")
    func machineFailure() throws {
        // Given / When: an old Tuist, a missing one and a supported one.
        let old = try #require(TuistVersionFloor.failure(found: "4.213.0"))
        let missing = try #require(TuistVersionFloor.failure(found: nil))

        // Then: the failures say what was found, what is needed and where to pin it; none when supported.
        #expect(old.subject == "Tuist version")
        #expect(old.message.contains("4.213.0") && old.message.contains(TuistVersionFloor.lowest))
        #expect(old.message.contains("mise.toml"))
        #expect(missing.message.contains("no Tuist version"))
        #expect(TuistVersionFloor.failure(found: TuistVersionFloor.lowest) == nil)
        #expect(TuistVersionFloor.stopLines(found: "4.213.0").first?.hasPrefix("✗") == true)
    }

    @Test("generate installs first only when the Tuist folder serving the manifests has a Package.swift")
    func install() throws {
        // Given: manifests in `Apps` and `Tuist/` at the root, first without a Package.swift.
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("armador-install-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: root) }
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Apps"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("Tuist"), withIntermediateDirectories: true)

        // When / Then: no install without it; an install at the manifests' folder with it.
        #expect(!GenerateInvocation.needsInstall(root: root, tuistDirectory: "Apps"))
        try Data("let package".utf8).write(to: root.appendingPathComponent("Tuist/Package.swift"))
        #expect(GenerateInvocation.needsInstall(root: root, tuistDirectory: "Apps"))
        #expect(GenerateInvocation.installArguments(tuistDirectory: "/repo/Apps") == ["install", "--path", "/repo/Apps"])
    }
}
