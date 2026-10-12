//
//  UploadCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 3 (ADR-0020 facet d): artifact-in upload to App Store Connect / TestFlight. Receives an
//  already-built, already-retained `.ipa`/`.pkg` and only pushes it — no archive, export, or re-sign —
//  so a failed upload is a pure, retryable retry from the retained copy. `altool --upload-package`
//  auto-detects the platform (iOS/macOS/visionOS), so there is no per-platform flag.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

struct UploadCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "upload",
        abstract: "Upload an app-store artifact to App Store Connect (altool --upload-package)."
    )

    @Argument(help: "Platform: ios | macos | visionos.")
    var platform: Platform

    @Option(name: .long, help: "Artifact path (default: the platform's app-store export).")
    var artifact: String?

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let path = artifact ?? layout.artifactURL(platform, .appStore).path

        guard FileManager.default.fileExists(atPath: path) else {
            throw ValidationError(
                "No artifact at \(path). Run `release export \(platform.rawValue) app-store` (and retain) first."
            )
        }

        let credentials = try ASCCredentials.load()
        try await Shell.run("xcrun", [
            "altool", "--upload-package", path,
            "--api-key", credentials.keyID,
            "--api-issuer", credentials.issuerID,
            "--output-format", "json",
            "--show-progress"
        ] + credentials.altoolKeyArguments)

        ArmadorLog.output.info("✓ uploaded \(platform.rawValue) app-store artifact to App Store Connect")
    }
}
