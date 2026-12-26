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

    /// Whether this is a trial's layout (``trial``).
    public let isTrial: Bool

    /// Ephemeral, gitignored working directory for archives, exports, and staged retain assets:
    /// `build/`, or `build/trial/` for a trial.
    public var buildDir: URL {
        let build = root.appendingPathComponent("build")
        return isTrial ? build.appendingPathComponent("trial") : build
    }

    /// The same repository's layout for a trial release. Everything a trial writes, its version record
    /// and archives included, sits in a folder no release step reads, so none of it can be taken for a
    /// release's, even under the same build number.
    public var trial: ReleaseLayout {
        ReleaseLayout(root: root, isTrial: true)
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
        self.init(root: root, isTrial: false)
    }

    private init(root: URL, isTrial: Bool) {
        self.root = root
        self.isTrial = isTrial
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
    /// browsable Organizer entry. A trial's archive stays in its own ``buildDir``: in the Organizer it
    /// could be distributed by hand as if it were a release.
    public func archiveURL(_ platform: Platform, version: ReleaseVersion) -> URL {
        let folder = isTrial ? buildDir : organizerArchivesDir.appendingPathComponent(version.organizerDateFolder)
        return folder.appendingPathComponent("\(archiveNamePrefix(platform))\(version.build).xcarchive")
    }

    /// What every archive name of a platform starts with; the build and the extension follow.
    func archiveNamePrefix(_ platform: Platform) -> String {
        "\(AppIdentity.name)-\(platform.rawValue) "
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
