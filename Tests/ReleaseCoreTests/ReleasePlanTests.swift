//
//  ReleasePlanTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

@Suite("ReleasePlan")
struct ReleasePlanTests {
    private func steps(trial: Bool, skipValidate: Bool = false, noUpload: Bool = false) -> [ReleasePlan.Step] {
        ReleasePlan.steps(trial: trial, platforms: [.iOS, .macOS], skipValidate: skipValidate, noUpload: noUpload)
    }

    @Test("a real release gates, builds each platform, publishes, then uploads")
    func realRelease() {
        // Given / When / Then: two platforms, every step in order.
        #expect(steps(trial: false) == [
            .requirePushedTag, .clearStagedArtifacts,
            .archive(.iOS), .auditArchive(.iOS), .exportAppStore(.iOS), .validate(.iOS),
            .archive(.macOS), .auditArchive(.macOS), .exportAppStore(.macOS), .validate(.macOS),
            .gitHubRelease, .upload
        ])
    }

    @Test("a trial builds each platform as the real release does, and nothing after")
    func trial() {
        // Given: the per-platform steps of the real release.
        let builds = steps(trial: false).dropFirst(2).dropLast(2)

        // When: the same platforms are tried.
        let trial = steps(trial: true)

        // Then: only the trial's folder is cleared first; no gate, no GitHub Release, no upload.
        #expect(trial == [.clearTrial] + builds)
    }

    @Test("an app on four platforms releases tvOS with the same steps as the others, and tries it with them too")
    func fourPlatforms() {
        // Given: the platforms of a default scheme that builds tvOS.
        let platforms: [Platform] = [.iOS, .macOS, .visionOS, .tvOS]
        let builds = platforms.flatMap { platform -> [ReleasePlan.Step] in
            [.archive(platform), .auditArchive(platform), .exportAppStore(platform), .validate(platform)]
        }

        // When: they are released, and tried.
        let release = ReleasePlan.steps(trial: false, platforms: platforms, skipValidate: false, noUpload: false)
        let trial = ReleasePlan.steps(trial: true, platforms: platforms, skipValidate: false, noUpload: false)

        // Then: tvOS has its archive, audit, export and validation in both, and one upload ends the release.
        #expect(release == [.requirePushedTag, .clearStagedArtifacts] + builds + [.gitHubRelease, .upload])
        #expect(trial == [.clearTrial] + builds)
    }

    @Test("--skip-validate drops the validation from both, --no-upload the upload from the real one")
    func flags() {
        // Given / When: each flag.
        let unvalidated = [steps(trial: true, skipValidate: true), steps(trial: false, skipValidate: true)]
        let kept = steps(trial: false, noUpload: true)

        // Then: no validation in either run, and a real release that ends with the GitHub Release.
        #expect(unvalidated.allSatisfy { !$0.contains(.validate(.iOS)) && !$0.contains(.validate(.macOS)) })
        #expect(kept.last == .gitHubRelease)
    }
}
