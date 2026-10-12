//
//  ValidateCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 1c (ADR-0020): validate an app-store artifact against App Store Connect before upload —
//  catches missing icons, bad entitlements, or a duplicate build number early. Only app-store
//  artifacts are validated (ad-hoc/development never touch ASC).
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

struct ValidateCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "validate",
        abstract: "Validate an app-store artifact against App Store Connect (altool --validate-app)."
    )

    @Argument(help: "Platform: ios | macos | visionos.")
    var platform: Platform

    @Option(name: .long, help: "Artifact path (default: the platform's app-store export).")
    var artifact: String?

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        let path = artifact ?? layout.artifactURL(platform, .appStore).path

        guard FileManager.default.fileExists(atPath: path) else {
            throw ValidationError("No artifact at \(path). Run `release export \(platform.rawValue) app-store` first.")
        }

        let credentials = try ASCCredentials.load()
        try await Shell.run("xcrun", [
            "altool", "--validate-app",
            "--file", path,
            "--api-key", credentials.keyID,
            "--api-issuer", credentials.issuerID,
            "--output-format", "json"
        ] + credentials.altoolKeyArguments)

        ArmadorLog.output.info("✓ validated \(platform.rawValue) app-store artifact")
    }
}
