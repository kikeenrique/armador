//
//  UploadCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The upload step of a release: pushes an already retained `.ipa`/`.pkg` to App Store Connect and
//  nothing else, so a failed upload is a plain retry from the retained copy. `altool --upload-package`
//  detects the platform itself.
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

    @Argument(help: "Platform: ios | macos | visionos | tvos.")
    var platform: Platform

    @Option(name: .long, help: "Artifact path (default: the platform's app-store export).")
    var artifact: String?

    @Flag(name: .long, help: UploadCheck.skipHelp)
    var skipUploadCheck = false

    func validate() throws {
        try platform.requireReleaseSupport(by: "upload")
        try platform.requireDeclared()
    }

    func run() async throws {
        try await UploadCheck.run(skip: skipUploadCheck, platforms: [platform], staged: artifact == nil)
        try await upload()
    }

    /// The upload alone — `upload-all` runs the app's upload check once, then this per platform.
    func upload() async throws {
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
