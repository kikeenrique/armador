//
//  StagedReleaseGate.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ReleaseCore

/// The I/O around `StagedRelease`, for every command that sends or files a build: it reads the version
/// record and the local release tags, so no such command can take a build that is no release's.
enum StagedReleaseGate {
    /// Refuses the app-store artifacts staged for `platforms` unless they are one release's.
    static func require(_ platforms: [Platform], layout: ReleaseLayout) async throws {
        try await require(StagedRelease.appStoreArtifacts(platforms, layout: layout), layout: layout)
    }

    /// Refuses `artifacts` unless they are one release's, as a `ValidationError`.
    static func require(_ artifacts: [StagedRelease.Artifact], layout: ReleaseLayout) async throws {
        let tags = try await ReleaseGit.releaseTags(ofBuilds: Set(artifacts.compactMap(\.build)))
        do {
            try StagedRelease.check(artifacts, tags: tags, record: StagedRelease.Record.read(layout))
        } catch {
            throw ValidationError(error.description)
        }
    }
}
