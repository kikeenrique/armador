//
//  MissingBuildFileError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The file a single release step needs and does not find, with the step that makes it.
///
/// `CustomStringConvertible` so the CLI prints a clean message.
public enum MissingBuildFileError: Error, Equatable, CustomStringConvertible {
    /// `export` finds no version record, so it cannot tell which archive to export.
    case versionRecord(Platform)
    /// `export` finds no archive of the recorded version at `path`.
    case archive(Platform, path: String)
    /// `export` finds no archive of the recorded version at `path`, and one of another build at `found`.
    case archiveOfAnotherBuild(Platform, path: String, found: String, recordedBuild: String)
    /// `validate` finds no app-store artifact at `path`.
    case appStoreArtifact(Platform, path: String)

    /// The message the command line prints.
    public var description: String {
        switch self {
        case let .versionRecord(platform):
            "No build/release-version.json — run `mise run archive \(platform.rawValue)` before exporting."
        case let .archive(platform, path):
            "No archive at \(path). Run `mise run archive \(platform.rawValue)` first."
        case let .archiveOfAnotherBuild(platform, path, found, recordedBuild):
            """
            No archive at \(path), the build in the version record. There is one of another build: \(found). \
            Run `mise run archive \(platform.rawValue) --build \(recordedBuild)` first; \
            it archives again, from the code as it is now.
            """
        case let .appStoreArtifact(platform, path):
            "No artifact at \(path). Run `mise run export \(platform.rawValue) app-store` first."
        }
    }
}
