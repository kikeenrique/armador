//
//  ReleaseLayout+OtherArchives.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension ReleaseLayout {
    /// The archives in `folder` and in its direct subfolders, which are the Organizer's dated ones. A
    /// folder that cannot be read has none: the search only adds a hint to an error.
    internal static func archives(under folder: URL) -> [URL] {
        let entries = contents(of: folder)
        let subfolders = entries.filter { $0.pathExtension != "xcarchive" }
        return (entries + subfolders.flatMap(contents(of:))).filter { $0.pathExtension == "xcarchive" }
    }

    private static func contents(of folder: URL) -> [URL] {
        (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
    }

    /// The error of an `export` that finds no archive of `platform` under the recorded `version`. Each
    /// lone `archive` rewrites the one version record, so the platform's archive may exist under another
    /// build: of `archives`, the one of the highest other build is named.
    func missingArchiveError(_ platform: Platform, version: ReleaseVersion, archives: [URL]) -> MissingBuildFileError {
        let path = archiveURL(platform, version: version).path
        let prefix = archiveNamePrefix(platform)
        let others = archives.compactMap { url -> (build: String, url: URL)? in
            let name = url.deletingPathExtension().lastPathComponent
            guard url.pathExtension == "xcarchive", name.hasPrefix(prefix) else {
                return nil
            }
            let build = String(name.dropFirst(prefix.count))
            return build == version.build ? nil : (build, url)
        }
        guard let latest = others.max(by: { $0.build.compare($1.build, options: .numeric) == .orderedAscending }) else {
            return .archive(platform, path: path)
        }
        return .archiveOfAnotherBuild(platform, path: path, found: latest.url.path, recordedBuild: version.build)
    }

    /// Every archive on disk where this layout keeps its own: the Organizer's folders, or a trial's folder.
    func archivesOnDisk() -> [URL] {
        Self.archives(under: isTrial ? buildDir : organizerArchivesDir)
    }
}
