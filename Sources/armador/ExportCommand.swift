//
//  ExportCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Phase 1b (ADR-0020): re-export a platform's archive for one distribution type. The archive is
//  re-signed for the chosen `method` at export time, so one archive serves every type. Writes the
//  templated ExportOptions.plist, runs `xcodebuild -exportArchive`, then moves the produced
//  `.ipa`/`.pkg` to the type-tagged path so multiple types coexist.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

struct ExportCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "export",
        abstract: "Export a platform's archive for a distribution type (app-store | ad-hoc | development | developer-id)."
    )

    @Argument(help: "Platform: ios | macos | visionos.")
    var platform: Platform

    @Argument(help: "Distribution type: app-store | ad-hoc | development | developer-id.")
    var type: DistributionType

    func run() async throws {
        guard type.supports(platform) else {
            throw ValidationError(
                "\(type.rawValue) is not available for \(platform.rawValue) (see ADR-0020 platform × type matrix)."
            )
        }

        let layout = ReleaseLayout.fromEnvironment()
        let fileManager = FileManager.default

        // The archive lives in the Organizer's dated folder under a name derived from the recorded
        // version — reconstruct the identical path from VersionState (no directory search).
        guard let version = VersionState.read(layout) else {
            throw ValidationError(
                "No build/release-version.json — run `release archive \(platform.rawValue)` before exporting."
            )
        }
        let archiveURL = layout.archiveURL(platform, version: version)

        guard fileManager.fileExists(atPath: archiveURL.path) else {
            throw ValidationError("No archive at \(archiveURL.path). Run `release archive \(platform.rawValue)` first.")
        }

        // Templated ExportOptions.plist for this type (only `method` + installer cert vary).
        let plist = ExportOptionsPlist.make(
            distributionType: type,
            teamID: ReleaseConfig.teamID,
            installerSigningCertificate: ExportOptionsPlist.installerCertificate(for: platform, distributionType: type)
        )
        let plistURL = layout.exportOptionsURL(platform, type)
        try fileManager.createDirectory(at: layout.exportOptionsDir, withIntermediateDirectories: true)
        try plist.write(to: plistURL, atomically: true, encoding: .utf8)

        // Fresh export dir so a stale artifact from a previous run can't be picked up.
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
        try? fileManager.removeItem(at: artifactURL)
        let produced = try exportedArtifact(in: exportDir, platform: platform, fileManager: fileManager)
        try fileManager.moveItem(at: produced, to: artifactURL)

        ArmadorLog.output.info("✓ exported \(platform.rawValue) \(type.rawValue) → \(artifactURL.path)")
    }

    /// Find the single `.ipa`/`.pkg` `xcodebuild -exportArchive` dropped in the export dir.
    private func exportedArtifact(in exportDir: URL, platform: Platform, fileManager: FileManager) throws -> URL {
        let contents = try fileManager.contentsOfDirectory(at: exportDir, includingPropertiesForKeys: nil)
        guard let match = contents.first(where: { $0.pathExtension == platform.artifactExtension }) else {
            throw ValidationError("No .\(platform.artifactExtension) found in \(exportDir.path) after export.")
        }
        return match
    }
}
