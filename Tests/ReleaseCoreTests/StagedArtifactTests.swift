//
//  StagedArtifactTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("StagedArtifact")
struct StagedArtifactTests {
    private func makeLayout() throws -> ReleaseLayout {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("staged-\(UUID().uuidString)")
        let layout = ReleaseLayout(root: root)
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        return layout
    }

    private func stage(_ platform: Platform, build: String?, layout: ReleaseLayout) throws {
        try Data("artifact".utf8).write(to: layout.artifactURL(platform, .appStore))
        if let build {
            try StagedArtifact.recordBuild(build, platform, .appStore, layout: layout)
        }
    }

    private func cleared(_ entries: [(Platform, DistributionType)]) -> Set<String> {
        Set(entries.filter { $0.1 == .appStore }.map(\.0.rawValue))
    }

    @Test("records and reads the build next to the artifact")
    func roundTrip() throws {
        // Given: nothing staged.
        let layout = try makeLayout()
        #expect(StagedArtifact.build(.iOS, .appStore, layout: layout) == nil)
        // When: an artifact is staged under a build.
        try stage(.iOS, build: "2609261200", layout: layout)
        // Then: the build reads back, from `<artifact>.build`.
        #expect(StagedArtifact.build(.iOS, .appStore, layout: layout) == "2609261200")
        #expect(StagedArtifact.buildURL(.iOS, .appStore, layout: layout).lastPathComponent
            == layout.artifactURL(.iOS, .appStore).lastPathComponent + ".build")

        // When: it is removed. Then: both the artifact and its record are gone.
        StagedArtifact.remove(.iOS, .appStore, layout: layout)
        #expect(StagedArtifact.build(.iOS, .appStore, layout: layout) == nil)
        #expect(!FileManager.default.fileExists(atPath: layout.artifactURL(.iOS, .appStore).path))
    }

    @Test("a run for one platform keeps another platform's artifact from the same build")
    func keepsSameBuild() throws {
        let layout = try makeLayout()
        try stage(.iOS, build: "2609261200", layout: layout)
        let toClear = StagedArtifact.toClear(for: [.macOS], build: "2609261200", layout: layout)
        #expect(cleared(toClear) == ["macos"])
    }

    @Test("a different or unrecorded build on another platform is cleared")
    func clearsStale() throws {
        let layout = try makeLayout()
        try stage(.iOS, build: "2609251533", layout: layout)
        #expect(cleared(StagedArtifact.toClear(for: [.macOS], build: "2609261200", layout: layout)) == ["ios", "macos"])

        try stage(.iOS, build: nil, layout: layout)
        try? FileManager.default.removeItem(at: StagedArtifact.buildURL(.iOS, .appStore, layout: layout))
        #expect(cleared(StagedArtifact.toClear(for: [.macOS], build: "2609261200", layout: layout)) == ["ios", "macos"])
    }

    @Test("lists every platform staged under the build, not just the last run's")
    func platformsStagedUnderBuild() throws {
        let layout = try makeLayout()
        try stage(.iOS, build: "2609261200", layout: layout)
        #expect(StagedArtifact.platforms(stagedUnder: "2609261200", .appStore, layout: layout) == [.iOS])
        try stage(.macOS, build: "2609261200", layout: layout)
        #expect(StagedArtifact.platforms(stagedUnder: "2609261200", .appStore, layout: layout) == [.iOS, .macOS])
        #expect(StagedArtifact.platforms(stagedUnder: "2609251533", .appStore, layout: layout).isEmpty)
    }

    @Test("a staged tvOS artifact is kept, listed and cleared by its build, as the others are")
    func tvArtifact() throws {
        // Given: tvOS and iOS staged under one build.
        let layout = try makeLayout()
        try stage(.iOS, build: "2609261200", layout: layout)
        try stage(.tvOS, build: "2609261200", layout: layout)

        // When / Then: both are listed, and a run for iOS from that build leaves tvOS alone.
        #expect(StagedArtifact.platforms(stagedUnder: "2609261200", .appStore, layout: layout) == [.iOS, .tvOS])
        #expect(cleared(StagedArtifact.toClear(for: [.iOS], build: "2609261200", layout: layout)) == ["ios"])

        // When / Then: a run for iOS from another build clears the TV's stale one too.
        #expect(cleared(StagedArtifact.toClear(for: [.iOS], build: "2609271200", layout: layout)) == ["ios", "tvos"])
    }

    @Test("targets are always cleared, even without a staged artifact")
    func clearsTargets() throws {
        let layout = try makeLayout()
        let toClear = StagedArtifact.toClear(for: Platform.releasable, build: "2609261200", layout: layout)
        #expect(toClear.count == Platform.releasable.count * DistributionType.allCases.count)
    }
}
