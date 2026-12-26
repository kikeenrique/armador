//
//  ReleaseHookEnvironment.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The variables armador sets for an app's release hook, so the hook is told what it checks instead of
//  guessing it (the newest archive for the platform goes wrong when steps are run by hand). They go in
//  the hook's environment, never as positional arguments: a task that declares one positional argument
//  would reject a second.
//

import Foundation

public enum ReleaseHookEnvironment {
    /// The `.xcarchive` armador has just written (``ReleaseLayout/archiveURL(_:version:)``).
    public static let archivePathVariable = "ARMADOR_ARCHIVE_PATH"
    /// The platform, as armador's commands spell it (`ios`, `macos`, `visionos`, `tvos`).
    public static let platformVariable = "ARMADOR_PLATFORM"
    /// The scheme archived or uploaded.
    public static let schemeVariable = "ARMADOR_SCHEME"
    /// The marketing version, `CFBundleShortVersionString`.
    public static let marketingVersionVariable = "ARMADOR_MARKETING_VERSION"
    /// The build number, `CFBundleVersion`.
    public static let buildNumberVariable = "ARMADOR_BUILD_NUMBER"

    /// The variables for the `release-archive-audit` hook run on `archive`, the archive of `platform`
    /// for `scheme` at `version`.
    public static func archiveAudit(archive: URL,
                                    platform: Platform,
                                    scheme: String,
                                    version: ReleaseVersion) -> [String: String] {
        [
            archivePathVariable: archive.path,
            platformVariable: platform.rawValue,
            schemeVariable: scheme,
            marketingVersionVariable: version.marketing,
            buildNumberVariable: version.build
        ]
    }

    /// The variables for the `release-upload-check` hook, run once before `platforms` are uploaded: the
    /// platform only when there is one, the build only when every platform's staged artifact records the
    /// same one (`builds`, in platform order), and the marketing version only when the archive record
    /// (`recorded`) is of that build. No archive path: an upload sends an export, not the archive.
    public static func uploadCheck(platforms: [Platform],
                                   scheme: String,
                                   builds: [String?],
                                   recorded: ReleaseVersion?) -> [String: String] {
        var variables = [schemeVariable: scheme]
        if platforms.count == 1, let platform = platforms.first {
            variables[platformVariable] = platform.rawValue
        }
        let known = builds.compactMap(\.self)
        guard !known.isEmpty, known.count == builds.count, Set(known).count == 1, let build = known.first else {
            return variables
        }
        variables[buildNumberVariable] = build
        if let recorded, recorded.build == build {
            variables[marketingVersionVariable] = recorded.marketing
        }
        return variables
    }
}
