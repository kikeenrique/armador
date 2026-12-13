//
//  TuistPathDump.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A path as `tuist dump` prints it: `{"pathString": "Sources/**", "type": "relativeToManifest"}`.
public struct TuistPathDump: Decodable, Equatable, Sendable {
    /// The path as the manifest wrote it.
    public let pathString: String
    /// What the path is relative to (`relativeToManifest`, `relativeToRoot`, …); nil when absent.
    public let type: String?

    public init(pathString: String, type: String? = nil) {
        self.pathString = pathString
        self.type = type
    }

    /// The path relative to the repository root, given the manifest's folder and the Tuist root's folder
    /// (both repository-relative, empty for the root itself), with `.` and `..` resolved; nil for an
    /// absolute path or one that climbs above the repository root.
    public func repositoryRelative(manifestDirectory: String, tuistRootDirectory: String) -> String? {
        if pathString.hasPrefix("/") || type == "absolute" {
            return nil
        }
        let base = type == "relativeToRoot" ? tuistRootDirectory : manifestDirectory
        return Self.normalised(base.isEmpty ? pathString : base + "/" + pathString)
    }

    /// `path` with empty and `.` components dropped and each `..` removing the component before it; nil
    /// when a `..` has nothing left to remove.
    public static func normalised(_ path: String) -> String? {
        var parts: [Substring] = []
        for part in path.split(separator: "/", omittingEmptySubsequences: true) where part != "." {
            if part == ".." {
                guard parts.popLast() != nil else {
                    return nil
                }
            } else {
                parts.append(part)
            }
        }
        return parts.joined(separator: "/")
    }
}
