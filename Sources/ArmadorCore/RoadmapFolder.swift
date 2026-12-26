//
//  RoadmapFolder.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The folder `armador roadmap show` reads.
public enum RoadmapFolder {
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
}
