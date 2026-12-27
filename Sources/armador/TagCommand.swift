//
//  TagCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

/// A release's first step: names the version, tags `HEAD` with it and records it, then stops for the
/// push.
///
/// Everything after — archive, export, validate, the GitHub Release, the upload — builds that pushed
/// tag, so no step waits on a push halfway through.
struct TagCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "tag",
        abstract: "Start a release: tag HEAD v<marketing>_<build> and record the version (then push the tag)."
    )

    @OptionGroup var options: TagOptions

    /// Tags `HEAD` with `version` and records it, refusing uncommitted changes and an existing tag.
    /// Returns the line that says so.
    static func tagHead(_ version: ReleaseVersion) async throws -> String {
        let uncommitted = try await ReleaseGit.uncommitted()
        guard uncommitted.isEmpty else {
            throw ValidationError(
                "Uncommitted changes to tracked files (\(uncommitted.count)): commit them first, "
                    + "the tag must be what gets built."
            )
        }
        guard await ReleaseGit.tagCommit(version.tag) == nil else {
            throw ValidationError("Tag \(version.tag) already exists.")
        }
        let head = try await ReleaseGit.head()
        try await Shell.run("git", ["tag", "-a", version.tag, head, "-m", "Release \(version.marketing) (\(version.build))"])
        let layout = ReleaseLayout.fromEnvironment()
        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try VersionState.write(version, commit: head, layout: layout)
        return "✓ tagged \(version.tag) → \(head.prefix(12)) (\(version.marketing), build \(version.build))"
    }

    func run() async throws {
        let version = options.version()
        let tagged = try await Self.tagHead(version)
        ArmadorLog.output.info("""
        \(tagged)
          Next:
            git push origin \(version.tag)
            mise run release-all      # archive, export, validate, GitHub Release, upload
        """)
    }
}
