//
//  RepositoryPath.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A path typed as a command's option, resolved against the repository.
public enum RepositoryPath {
    /// The file or folder `path` names: a relative path from the repository's `root`, an absolute one as
    /// it is.
    public static func url(_ path: String, root: URL) -> URL {
        path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path)
    }

    /// `path` from the repository's `root`: a relative path as typed, an absolute one without the root,
    /// empty for the root itself; nil for an absolute path outside the repository.
    ///
    /// For a path whose text goes further than the file it names, such as the start of the source paths a
    /// report prints: an absolute one there would carry a folder of this machine.
    public static func fromRoot(_ path: String, root: URL) -> String? {
        path.hasPrefix("/") ? relative(URL(fileURLWithPath: path), to: root) : path
    }

    /// The path of `item` from `folder`, empty when they are the same; nil when `item` is not in `folder`.
    ///
    /// The paths are compared as written, then with their symbolic links resolved, since two spellings may
    /// name one folder (`/var` and `/private/var`).
    public static func relative(_ item: URL, to folder: URL) -> String? {
        remainder(of: item.standardizedFileURL.pathComponents, after: folder.standardizedFileURL.pathComponents)
            ?? remainder(of: resolvedComponents(item), after: resolvedComponents(folder))
    }

    private static func remainder(of item: [String], after folder: [String]) -> String? {
        item.starts(with: folder) ? item.dropFirst(folder.count).joined(separator: "/") : nil
    }

    /// The components of `url` with the links of its existing part resolved: a folder still to be created
    /// resolves through the one that will hold it.
    private static func resolvedComponents(_ url: URL) -> [String] {
        var existing = url.standardizedFileURL
        var missing: [String] = []
        while existing.path != "/", !FileManager.default.fileExists(atPath: existing.path) {
            missing.insert(existing.lastPathComponent, at: 0)
            existing.deleteLastPathComponent()
        }
        return existing.resolvingSymlinksInPath().pathComponents + missing
    }
}
