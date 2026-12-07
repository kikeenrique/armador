//
//  BuildEnvironmentTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

/// `BUILD_ENV`'s pairs reach every `tuist` and `xcodebuild` launch and no other; a malformed value is a
/// configuration error, never a silently shorter environment.
@Suite("BuildEnvironment")
struct BuildEnvironmentTests {
    @Test("an unset or blank BUILD_ENV adds nothing")
    func emptyValue() throws {
        // Given/When/Then: no value and a blank value both parse to no pair.
        #expect(try BuildEnvironment.parse(nil).isEmpty)
        #expect(try BuildEnvironment.parse("   ").isEmpty)
    }

    @Test("BUILD_ENV parses space-separated NAME=value pairs, each split at its first equals sign")
    func pairs() throws {
        // Given: two pairs, one with an `=` in its value and one with an empty value, spaced unevenly.
        let value = "  EXAMPLE_FLAG=1   OTHER=a=b EMPTY= "

        // When: it is parsed.
        let pairs = try BuildEnvironment.parse(value)

        // Then: each name maps to everything after its first `=`.
        #expect(pairs == ["EXAMPLE_FLAG": "1", "OTHER": "a=b", "EMPTY": ""])
    }

    @Test("a repeated name keeps its last value")
    func repeatedName() throws {
        // Given/When/Then: the later entry wins, as it would in a shell assignment list.
        #expect(try BuildEnvironment.parse("EXAMPLE_FLAG=1 EXAMPLE_FLAG=2") == ["EXAMPLE_FLAG": "2"])
    }

    @Test("entries without an equals sign or with an empty name are reported together")
    func invalidEntries() {
        // Given: one good pair between an entry without `=` and an entry with no name.
        let value = "EXAMPLE_FLAG MORE=1 =2"

        // When/Then: parsing throws, naming both bad entries in order.
        #expect(throws: BuildEnvironmentError(invalidEntries: ["EXAMPLE_FLAG", "=2"])) {
            try BuildEnvironment.parse(value)
        }
    }

    @Test("the error names the variable and every bad entry")
    func errorDescription() {
        // Given: an error for two entries.
        let error = BuildEnvironmentError(invalidEntries: ["EXAMPLE_FLAG", "=2"])

        // When/Then: its text says what is wrong and where to fix it.
        #expect(error.description.contains("BUILD_ENV must be space-separated NAME=value pairs"))
        #expect(error.description.contains("'EXAMPLE_FLAG', '=2'"))
        #expect(error.description.contains("mise.toml [env]"))
    }

    @Test("only tuist and xcodebuild receive the pairs, by name or by path")
    func appliesToBuildTools() {
        // Given/When/Then: the two build tools match on their last path component; nothing else does.
        #expect(BuildEnvironment.applies(to: "xcodebuild"))
        #expect(BuildEnvironment.applies(to: "tuist"))
        #expect(BuildEnvironment.applies(to: "/Applications/Xcode.app/Contents/Developer/usr/bin/xcodebuild"))
        #expect(!BuildEnvironment.applies(to: "xcrun"))
        #expect(!BuildEnvironment.applies(to: "xcsift"))
        #expect(!BuildEnvironment.applies(to: "git"))
    }

    @Test("additions are the pairs for a build tool and nothing for any other program")
    func additions() throws {
        // Given: an environment that sets BUILD_ENV.
        let environment = ["BUILD_ENV": "EXAMPLE_FLAG=1"]

        // When/Then: tuist and xcodebuild get the pair; xcrun gets nothing, even with a malformed value.
        #expect(try BuildEnvironment.additions(for: "tuist", environment: environment) == ["EXAMPLE_FLAG": "1"])
        #expect(try BuildEnvironment.additions(for: "xcodebuild", environment: environment) == ["EXAMPLE_FLAG": "1"])
        #expect(try BuildEnvironment.additions(for: "xcrun", environment: environment).isEmpty)
        #expect(try BuildEnvironment.additions(for: "xcrun", environment: ["BUILD_ENV": "broken"]).isEmpty)
    }

    @Test("Shell's launch environment adds the pairs under the caller's own overrides")
    func shellChildOverrides() throws {
        // Given: BUILD_ENV setting two variables, one of which the caller also sets.
        let environment = ["BUILD_ENV": "EXAMPLE_FLAG=1 DEVELOPER_DIR=/from-build-env"]
        let callerOverrides = ["DEVELOPER_DIR": "/pinned"]

        // When: the overrides of an xcodebuild launch and of an xcrun launch are computed.
        let build = try Shell.childOverrides(for: "xcodebuild", merging: callerOverrides, environment: environment)
        let other = try Shell.childOverrides(for: "xcrun", merging: callerOverrides, environment: environment)

        // Then: xcodebuild gets the pair and the caller's pinned value; xcrun gets only the caller's.
        #expect(build == ["EXAMPLE_FLAG": "1", "DEVELOPER_DIR": "/pinned"])
        #expect(other == ["DEVELOPER_DIR": "/pinned"])
    }

    @Test("without BUILD_ENV a build tool's launch environment is the caller's, unchanged")
    func shellChildOverridesDefault() throws {
        // Given/When/Then: nothing is added, so the launch inherits exactly as before.
        #expect(try Shell.childOverrides(for: "tuist", merging: [:], environment: [:]).isEmpty)
        #expect(try Shell.childOverrides(for: "xcodebuild", merging: ["A": "1"], environment: [:]) == ["A": "1"])
    }

    @Test("a malformed BUILD_ENV stops a build tool's launch before it starts")
    func shellChildOverridesMalformed() {
        // Given/When/Then: the configuration error surfaces from the launch environment.
        #expect(throws: BuildEnvironmentError.self) {
            try Shell.childOverrides(for: "tuist", merging: [:], environment: ["BUILD_ENV": "EXAMPLE_FLAG"])
        }
    }
}
