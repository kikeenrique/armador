//
//  ValidateCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Release phase 1c (ADR-0002): validates the app-store artifact against App Store Connect before
//  upload, so a missing icon, a bad entitlement or a duplicate build number fails early. Ad-hoc and
//  development exports never reach App Store Connect.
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

    @Argument(help: "Platform: ios | macos | visionos | tvos.")
    var platform: Platform

    @Option(name: .long, help: "Artifact path (default: the platform's app-store export).")
    var artifact: String?

    func validate() throws {
        try platform.requireReleaseSupport(by: "validate")
        try platform.requireDeclared()
    }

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
