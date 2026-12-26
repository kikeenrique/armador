//
//  ExportCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

/// Release phase 1b (ADR-0002): exports a platform's archive for one distribution type.
///
/// The archive is re-signed for the type at export time, so one archive serves every type; the
/// product moves to a type-tagged path so several types coexist.
struct ExportCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Export a platform's archive for a distribution type (app-store | ad-hoc | development | developer-id)."
    )

    @Argument(help: "Platform: ios | macos | visionos | tvos.")
    var platform: Platform

    @Argument(help: "Distribution type: app-store | ad-hoc | development | developer-id.")
    var type: DistributionType

    func validate() throws {
        try platform.requireReleaseSupport(by: "export")
        try platform.requireDeclared()
    }

    func run() async throws {
        try await export(layout: .fromEnvironment())
    }

    /// The export itself, of the archive recorded in `layout` and into it.
    func export(layout: ReleaseLayout) async throws {
        guard type.supports(platform) else {
            throw ValidationError(
                "\(type.rawValue) is not available for \(platform.rawValue) (see ADR-0002 platform × type matrix)."
            )
        }
        try await XcodePinGate.require()
        let teamID = try ReleaseConfig.teamID()

        let fileManager = FileManager.default

        // The archive's path derives from the recorded version, so no directory search is needed.
        guard let version = VersionState.read(layout) else {
            throw ValidationError(
                "No build/release-version.json — run `release archive \(platform.rawValue)` before exporting."
            )
        }
        let archiveURL = layout.archiveURL(platform, version: version)

        guard fileManager.fileExists(atPath: archiveURL.path) else {
            throw ValidationError("No archive at \(archiveURL.path). Run `release archive \(platform.rawValue)` first.")
        }

        let plist = ExportOptionsPlist.make(
            distributionType: type,
            teamID: teamID,
            installerSigningCertificate: ExportOptionsPlist.installerCertificate(for: platform, distributionType: type)
        )
        let plistURL = layout.exportOptionsURL(platform, type)
        try fileManager.createDirectory(at: layout.exportOptionsDir, withIntermediateDirectories: true)
        try plist.write(to: plistURL, atomically: true, encoding: .utf8)

        // A fresh export directory, so a stale artifact cannot be picked up.
        let exportDir = layout.exportDir(platform, type)
        try? fileManager.removeItem(at: exportDir)

        try await Shell.run("xcodebuild", [
            "-exportArchive",
            "-archivePath", archiveURL.path,
            "-exportPath", exportDir.path,
            "-exportOptionsPlist", plistURL.path,
            "-allowProvisioningUpdates"
        ])

        let artifactURL = layout.artifactURL(platform, type)
        StagedArtifact.remove(platform, type, layout: layout)
        let produced = try exportedArtifact(in: exportDir, platform: platform, fileManager: fileManager)
        try fileManager.moveItem(at: produced, to: artifactURL)
        // The build beside the artifact, so retain and upload-all can tell which build it is from.
        try StagedArtifact.recordBuild(version.build, platform, type, layout: layout)

        ArmadorLog.output.info("✓ exported \(platform.rawValue) \(type.rawValue) (\(version.build)) → \(artifactURL.path)")
    }

    /// The `.ipa`/`.pkg` `xcodebuild -exportArchive` dropped in the export directory.
    private func exportedArtifact(in exportDir: URL, platform: Platform, fileManager: FileManager) throws -> URL {
        let contents = try fileManager.contentsOfDirectory(at: exportDir, includingPropertiesForKeys: nil)
        guard let match = contents.first(where: { $0.pathExtension == platform.artifactExtension }) else {
            throw ValidationError("No .\(platform.artifactExtension) found in \(exportDir.path) after export.")
        }
        return match
    }
}
