//
//  RoadmapFolder.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The folder an `armador roadmap` command works on: the one `--directory` names.
public enum RoadmapFolder {
    /// The folder every `armador roadmap` command takes when none is typed.
    public static let standard = "documentation/roadmap"

    /// The folder `directory` names: a relative path from the repository's `root`, an absolute one as it
    /// is.
    ///
    /// - Throws: ``RoadmapFolderError`` when it is not a folder on disk, so a mistyped path never reads as
    ///   a roadmap with no board.
    public static func locate(_ directory: String,
                              root: URL,
                              fileManager: FileManager = .default) throws(RoadmapFolderError) -> URL {
        let folder = directory.hasPrefix("/")
            ? URL(fileURLWithPath: directory)
            : root.appendingPathComponent(directory)
        var isFolder: ObjCBool = false
        guard fileManager.fileExists(atPath: folder.path, isDirectory: &isFolder) else {
            throw .missing(directory)
        }
        guard isFolder.boolValue else {
            throw .notAFolder(directory)
        }
        return folder
    }

    /// The path of the folder `directory` names, from the repository's `root`: what a rotation compares
    /// with the paths git lists. An absolute folder outside the repository gets a path that climbs with `..`.
    ///
    /// Symbolic links are resolved on both sides of an absolute path, since the two may spell one folder
    /// differently (`/var` and `/private/var`).
    public static func rootRelativePath(_ directory: String, root: URL) -> String {
        guard directory.hasPrefix("/") else {
            return RoadmapInboundLinks.normalized(directory)
        }
        let folder = URL(fileURLWithPath: directory).resolvingSymlinksInPath().pathComponents
        let base = root.resolvingSymlinksInPath().pathComponents
        let shared = zip(folder, base).prefix { $0 == $1 }.count
        let climbs = Array(repeating: "..", count: base.count - shared)
        return (climbs + folder.dropFirst(shared)).joined(separator: "/")
    }
}
