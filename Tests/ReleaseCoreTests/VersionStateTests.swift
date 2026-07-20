//
//  VersionStateTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("VersionState")
struct VersionStateTests {
    private func makeLayout() throws -> ReleaseLayout {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("vs-\(UUID().uuidString)")
        try FileManager.default.createDirectory(
            at: root.appendingPathComponent("build"),
            withIntermediateDirectories: true
        )
        return ReleaseLayout(root: root)
    }

    @Test("write then read round-trips version + commit")
    func roundTrip() throws {
        let layout = try makeLayout()
        let version = ReleaseVersion(marketing: "2026.07.100", build: "2607190836")
        try VersionState.write(version, commit: "abc123def456", layout: layout)
        #expect(VersionState.read(layout) == version)
        #expect(VersionState.readCommit(layout) == "abc123def456")
    }

    @Test("read + readCommit are nil when no record exists")
    func missing() throws {
        let layout = try makeLayout()
        #expect(VersionState.read(layout) == nil)
        #expect(VersionState.readCommit(layout) == nil)
    }

    @Test("decodes an older record with no commit field (backward compat)")
    func backwardCompat() throws {
        let layout = try makeLayout()
        let json = #"{"marketing":"2026.07.100","build":"2607190836"}"#
        try Data(json.utf8).write(to: layout.buildDir.appendingPathComponent("release-version.json"))
        #expect(VersionState.read(layout) == ReleaseVersion(marketing: "2026.07.100", build: "2607190836"))
        #expect(VersionState.readCommit(layout) == nil)
    }

    @Test("resolveBuildCommit prefers recorded, then tag target, then HEAD; skips blank/nil")
    func resolveOrder() {
        #expect(VersionState.resolveBuildCommit(recorded: "rec", taggedTarget: "tag", head: "head") == "rec")
        #expect(VersionState.resolveBuildCommit(recorded: nil, taggedTarget: "tag", head: "head") == "tag")
        #expect(VersionState.resolveBuildCommit(recorded: "", taggedTarget: "tag", head: "head") == "tag")
        #expect(VersionState.resolveBuildCommit(recorded: nil, taggedTarget: nil, head: "head") == "head")
        #expect(VersionState.resolveBuildCommit(recorded: nil, taggedTarget: "", head: "head") == "head")
    }
}
