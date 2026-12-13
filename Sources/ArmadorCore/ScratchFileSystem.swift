//
//  ScratchFileSystem.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `clean-scratch` reads from the file system to plan a run — closures, so every guard of
/// ``ScratchCleanPlan`` is tested against a described tree, and against a real fixture through ``live``.
public struct ScratchFileSystem: Sendable {
    /// The real file system, through `FileManager`.
    public static let live = ScratchFileSystem(
        hasGitEntry: { directory in
            FileManager.default.fileExists(atPath: directory + "/.git")
        },
        isSymbolicLink: { path in
            let type = try? FileManager.default.attributesOfItem(atPath: path)[.type] as? FileAttributeType
            return type == .typeSymbolicLink
        },
        entries: { directory in
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: directory, isDirectory: &isDirectory), isDirectory.boolValue else {
                return []
            }
            return (try? FileManager.default.contentsOfDirectory(atPath: directory)) ?? []
        }
    )

    /// Whether the directory holds a `.git` entry — a directory, or the file a worktree has.
    public var hasGitEntry: @Sendable (_ directory: String) -> Bool
    /// Whether the path is itself a symbolic link (not followed).
    public var isSymbolicLink: @Sendable (_ path: String) -> Bool
    /// The names directly in a directory, dot-entries included; none when it is missing or not a directory.
    public var entries: @Sendable (_ directory: String) -> [String]

    public init(hasGitEntry: @escaping @Sendable (String) -> Bool,
                isSymbolicLink: @escaping @Sendable (String) -> Bool,
                entries: @escaping @Sendable (String) -> [String]) {
        self.hasGitEntry = hasGitEntry
        self.isSymbolicLink = isSymbolicLink
        self.entries = entries
    }
}
