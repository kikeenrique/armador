//
//  UploadCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The upload step of a release: pushes one platform's staged `.ipa`/`.pkg` to App Store Connect and
//  nothing else, so a failed upload is a plain retry. It takes no path: only a staged artifact records
//  its build, which `StagedReleaseGate` needs. `altool --upload-package` detects the platform itself.
//

import ArgumentParser
import Logging
import ReleaseCore

struct UploadCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "upload",
        abstract: "Upload a release's app-store artifact for one platform to App Store Connect (altool --upload-package)."
    )

    @Argument(help: "Platform: ios | macos | visionos | tvos.")
    var platform: Platform

    @Flag(name: .long, help: UploadCheck.skipHelp)
    var skipUploadCheck = false

    func validate() throws {
        try platform.requireReleaseSupport(by: "upload")
        try platform.requireDeclared()
    }

    func run() async throws {
        try await StagedReleaseGate.require([platform], layout: .fromEnvironment())
        try await UploadCheck.run(skip: skipUploadCheck, platforms: [platform])
        try await upload()
    }

    /// The upload alone, which checks nothing: `upload-all` runs `StagedReleaseGate` and the app's upload
    /// check once for all its platforms, then this per platform.
    func upload() async throws {
        let path = ReleaseLayout.fromEnvironment().artifactURL(platform, .appStore).path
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
