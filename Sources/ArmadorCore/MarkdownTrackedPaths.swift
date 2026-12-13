//
//  MarkdownTrackedPaths.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  What a link may name: a file git tracks, or a folder holding one. The disk is not the answer
//  because a developer's checkout carries untracked and ignored files a clean CI checkout lacks, so a
//  link to one would pass locally and fail there. The caller leaves out a tracked file that is gone
//  from disk (a deletion not yet staged, as `roadmap rotate` leaves one): a link to it is dead the
//  moment that deletion is committed, and the check says so before then.
//

/// The repo-relative paths a Markdown link may resolve to.
public struct MarkdownTrackedPaths: Sendable {
    /// The `git` arguments that list every tracked file, NUL-separated.
    public static let gitArguments = ["ls-files", "-z"]

    private let paths: Set<String>

    /// The index of `files` (repo-relative tracked paths) and every folder above each of them; the
    /// repo root is `.`.
    public init(files: [String]) {
        var paths = Set(["."])
        for file in files {
            var components = file.split(separator: "/")
            while !components.isEmpty {
                paths.insert(components.joined(separator: "/"))
                components.removeLast()
            }
        }
        self.paths = paths
    }

    /// Whether `path` (repo-relative, normalized) is a tracked file or a folder holding one.
    public func contains(_ path: String) -> Bool {
        paths.contains(path)
    }
}
