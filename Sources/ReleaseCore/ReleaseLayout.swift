//
//  ReleaseLayout.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The on-disk conventions the phases share: the ephemeral, gitignored `build/` working dir, the
//  per-platform `.xcarchive`, and the type-tagged export artifact names
//  (`ExampleApp-<platform>-<type>.{ipa,pkg}`) so multiple distribution types coexist (ADR-0002 plan §1b).
//

import Foundation

public struct ReleaseLayout: Sendable {
    /// Repo root (defaults to `MISE_PROJECT_ROOT`, falling back to the current directory).
    public let root: URL

    /// Ephemeral, gitignored working directory for archives, exports, and staged retain assets.
    public var buildDir: URL {
        root.appendingPathComponent("build")
    }

    public var exportOptionsDir: URL {
        buildDir.appendingPathComponent("export-options")
    }

    /// Xcode Organizer's archive root — `~/Library/Developer/Xcode/Archives`. Archiving here (instead of
    /// the gitignored `build/` dir) makes every build show up in Xcode → Window → Organizer for manual
    /// distribution, symbol upload, or inspection, alongside the CLI's own export/retain flow.
    public var organizerArchivesDir: URL {
        FileManager.default
            .homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Developer/Xcode/Archives")
    }

    /// `documentation/releases/` — the git-tracked manifest of every retained release.
    public var releaseRecordsDir: URL {
        root.appendingPathComponent("documentation/releases")
    }

    public init(root: URL) {
        self.root = root
    }

    public static func fromEnvironment() -> ReleaseLayout {
        let path = ProcessInfo.processInfo.environment["MISE_PROJECT_ROOT"]
            ?? FileManager.default.currentDirectoryPath
        return ReleaseLayout(root: URL(fileURLWithPath: path))
    }

    /// A platform's `.xcarchive`, under the Organizer's build-dated subfolder with a deterministic,
    /// per-build name (`<app name>-<platform> <build>.xcarchive`). The path derives entirely from the
    /// recorded ``ReleaseVersion``, so `archive`, `export`, and `retain` each recompute the identical
    /// path — no directory search — while the dated folder + per-build name keep each build a distinct,
    /// browsable Organizer entry.
    public func archiveURL(_ platform: Platform, version: ReleaseVersion) -> URL {
        organizerArchivesDir
            .appendingPathComponent(version.organizerDateFolder)
            .appendingPathComponent("\(AppIdentity.name)-\(platform.rawValue) \(version.build).xcarchive")
    }

    /// The export **directory** for one platform × type (`-exportArchive -exportPath`).
    public func exportDir(_ platform: Platform, _ type: DistributionType) -> URL {
        buildDir.appendingPathComponent("export-\(platform.rawValue)-\(type.artifactTag)")
    }

    /// The final, type-tagged artifact path: `build/<app name>-<platform>-<type>.{ipa,pkg}`.
    public func artifactURL(_ platform: Platform, _ type: DistributionType) -> URL {
        let name = "\(AppIdentity.name)-\(platform.rawValue)-\(type.artifactTag).\(platform.artifactExtension)"
        return buildDir.appendingPathComponent(name)
    }

    /// `build/dSYMs-<platform>.zip` — dSYMs are distribution-type-agnostic (one zip per platform).
    public func dSYMsZipURL(_ platform: Platform) -> URL {
        buildDir.appendingPathComponent("dSYMs-\(platform.rawValue).zip")
    }

    public func exportOptionsURL(_ platform: Platform, _ type: DistributionType) -> URL {
        exportOptionsDir.appendingPathComponent("ExportOptions-\(platform.rawValue)-\(type.artifactTag).plist")
    }
}
