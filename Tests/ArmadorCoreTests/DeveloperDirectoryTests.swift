//
//  DeveloperDirectoryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("DeveloperDirectory")
struct DeveloperDirectoryTests {
    private static let pinned = "/Applications/Xcode-26.6.app/Contents/Developer"

    /// A file-exists probe that answers yes for `usr/bin/xcodebuild` under each of `directories`, so
    /// an Xcode of either generation can be described on a machine that has neither.
    private static func probe(validDirectories: [String]) -> (String) -> Bool {
        { path in
            validDirectories.contains { path == "\($0)/\(DeveloperDirectory.probeRelativePath)" }
        }
    }

    /// The environment `mise run` hands armador: the derived directory and the pin it came from.
    private static func miseEnvironment(path: String, version: String?) -> [String: String] {
        var environment = [DeveloperDirectory.variableName: path]
        if let version {
            environment[DeveloperDirectory.versionVariableName] = version
        }
        return environment
    }

    @Test("the derived DEVELOPER_DIR is read, together with the XCODE_VERSION pin behind it")
    func readsTheDerivedDirectoryAndThePin() throws {
        // Given: the environment a `mise run` produces from mise.toml [env].
        let environment = Self.miseEnvironment(path: Self.pinned, version: "26.6")

        // When: the run's Xcode is read.
        let resolved = try DeveloperDirectory.required(environment: environment,
                                                       fileExists: Self.probe(validDirectories: [Self.pinned]))

        // Then: both facts, and a log line that names the pin rather than only a path.
        #expect(resolved.path == Self.pinned)
        #expect(resolved.xcodeVersion == "26.6")
        #expect(resolved.attribution.contains("26.6"))
        #expect(resolved.attribution.contains(Self.pinned))
    }

    @Test("an UNSET DEVELOPER_DIR is an error naming the pin it should have come from")
    func unsetIsAnError() {
        // Given: an environment with no DEVELOPER_DIR — armador run outside `mise`.
        // When/Then: it refuses, and the message says where the value comes from and offers no
        // `xcode-select` fallback, because armador has none.
        let error = #expect(throws: DeveloperDirectoryError.self) {
            try DeveloperDirectory.required(environment: [:],
                                            fileExists: Self.probe(validDirectories: []))
        }
        #expect(error == .notSet)
        let description = error?.description ?? ""
        #expect(description.contains("mise.toml [env]"))
        #expect(description.contains("XCODE_VERSION"))
        #expect(!description.contains("xcode-select -s"), "armador offers no machine-global escape hatch")
    }

    @Test("an EMPTY DEVELOPER_DIR is unset, not the root directory")
    func emptyIsUnset() {
        // Given: the variable present but whitespace only — the shape a CI block produces when the
        // value it interpolated was itself empty.
        let environment = [DeveloperDirectory.variableName: "   \n"]

        // When/Then: the same refusal as an absent variable, never a path of "/".
        #expect(throws: DeveloperDirectoryError.notSet) {
            try DeveloperDirectory.required(environment: environment,
                                            fileExists: Self.probe(validDirectories: []))
        }
    }

    @Test("a .app bundle path is normalised to its Contents/Developer, trailing slash and all")
    func bundlePathIsNormalised() throws {
        // Given: the BUNDLE spelling, with a trailing slash and a stray newline.
        let environment = Self.miseEnvironment(path: " /Applications/Xcode-26.6.app/ \n", version: "26.6")

        // When: the run's Xcode is read.
        let resolved = try DeveloperDirectory.required(environment: environment,
                                                       fileExists: Self.probe(validDirectories: [Self.pinned]))

        // Then: trimmed, de-slashed, and given the Contents/Developer it was missing.
        #expect(resolved.path == Self.pinned)
    }

    @Test("a path that is not a toolchain fails naming the path and what was probed for")
    func nonToolchainPathFails() {
        // Given: a DEVELOPER_DIR pointing at a directory with no usr/bin/xcodebuild under it — a
        // stale exported value, or a pin naming an Xcode that has since been removed.
        let bogus = "/Applications/NotAnXcode/Contents/Developer"
        let environment = Self.miseEnvironment(path: bogus, version: "26.6")

        // When/Then: it refuses, naming both, and points back at the single pin.
        let error = #expect(throws: DeveloperDirectoryError.self) {
            try DeveloperDirectory.required(environment: environment,
                                            fileExists: Self.probe(validDirectories: []))
        }
        let description = error?.description ?? ""
        #expect(description.contains(bogus))
        #expect(description.contains(DeveloperDirectory.probeRelativePath))
        #expect(description.contains("XCODE_VERSION"))
    }

    @Test("a `~` is NOT expanded — the error names the literal value that failed")
    func tildeIsNotExpanded() {
        // Given: a hand-set value whose tilde a shell would normally have expanded already.
        let environment = [DeveloperDirectory.variableName: "~/Applications/Xcode.app"]

        // When/Then: it fails carrying the path as written, so the reader sees what was tried.
        let error = #expect(throws: DeveloperDirectoryError.self) {
            try DeveloperDirectory.required(environment: environment,
                                            fileExists: Self.probe(validDirectories: []))
        }
        #expect(error?.description.contains("~/Applications/Xcode.app/Contents/Developer") == true)
    }

    @Test("the toolchain travels to a child EXPLICITLY, not only by inheritance")
    func toolchainIsHandedToChildren() throws {
        // Given: a run under the pin.
        let resolved = try DeveloperDirectory.required(environment: Self.miseEnvironment(path: Self.pinned,
                                                                                         version: "26.6"),
                                                       fileExists: Self.probe(validDirectories: [Self.pinned]))

        // When/Then: both names are handed to a child process, so a future call site that builds a
        // child environment from scratch cannot drop the Xcode — and the threaded environment keeps
        // the mise [env] facts beside it.
        #expect(resolved.environmentOverride == [
            DeveloperDirectory.variableName: Self.pinned,
            DeveloperDirectory.versionVariableName: "26.6"
        ])
        #expect(resolved.merged(into: ["SIM_OS_VERSION": "26.5"]) == [
            "SIM_OS_VERSION": "26.5",
            DeveloperDirectory.variableName: Self.pinned,
            DeveloperDirectory.versionVariableName: "26.6"
        ])
    }

    @Test("a DEVELOPER_DIR with no pin beside it resolves, and says so")
    func directoryWithoutAPin() throws {
        // Given: a DEVELOPER_DIR set by something other than mise — possible, and not an error.
        let environment = Self.miseEnvironment(path: Self.pinned, version: nil)

        // When: the run's Xcode is read.
        let resolved = try DeveloperDirectory.required(environment: environment,
                                                       fileExists: Self.probe(validDirectories: [Self.pinned]))

        // Then: the path stands alone, the log line falls back to it, and no pin is invented. (The
        // pin CHECK in `armador machine` refuses this state for a lane; reading one does not.)
        #expect(resolved.xcodeVersion == nil)
        #expect(resolved.attribution == "Xcode at \(Self.pinned)")
        #expect(resolved.environmentOverride == [DeveloperDirectory.variableName: Self.pinned])
    }
}
