//
//  RoadmapFolderError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why an `armador roadmap` command has no folder to work on; each case carries the path as typed.
public enum RoadmapFolderError: Error, Equatable, Sendable {
    /// Nothing exists at the path.
    case missing(String)
    /// The path is a file.
    case notAFolder(String)

    /// The line printed on stderr.
    public var message: String {
        switch self {
        case let .missing(path):
            "✗ roadmap: the folder \(path) does not exist"
        case let .notAFolder(path):
            "✗ roadmap: \(path) is not a folder"
        }
    }
}
