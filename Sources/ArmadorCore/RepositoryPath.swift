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
}
