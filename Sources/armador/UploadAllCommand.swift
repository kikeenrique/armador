//
//  UploadAllCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 3 of a coordinated release (ADR-0020): upload every requested platform's app-store artifact to
//  App Store Connect. The deliberate second half of the `release-all` / `upload-all` split — nothing here
//  builds or re-signs; it only pushes the already-built, already-retained artifacts, so a failed upload is
//  a pure retry. Drives the per-platform `UploadCommand` so there is one upload implementation.
//

import ArgumentParser
import Logging
import ReleaseCore

struct UploadAllCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "upload-all",
        abstract: "Upload every requested platform's app-store artifact to App Store Connect (phase 3 of a coordinated release)."
    )

    @Option(name: .long, help: "Comma-separated platforms (default: ios,macos,visionos).")
    var platforms: String = Platform.allCases.map(\.rawValue).joined(separator: ",")

    func run() async throws {
        let targets = try ReleaseAllCommand.parsePlatforms(platforms)
        for platform in targets {
            ArmadorLog.output.info("\n── upload \(platform.rawValue) ──")
            try await UploadCommand.parse([platform.rawValue]).run()
        }
        ArmadorLog.output.info("""

        ✓ upload-all complete for \(targets.map(\.rawValue).joined(separator: ", ")).
          Publish the GitHub Release when the tag is pushed: mise run publish-release
        """)
    }
}
