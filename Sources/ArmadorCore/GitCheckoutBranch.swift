//
//  GitCheckoutBranch.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The checkout's current branch, read from git's `HEAD` file rather than by running git: `.git/HEAD`
//  in a plain checkout, or — in a worktree, where `.git` is a file saying `gitdir: <path>` — that
//  directory's `HEAD`. `ref: refs/heads/<branch>` gives the branch; a detached HEAD (a bare sha) or
//  anything unreadable gives `nil`. Used for the test report's title off CI. Linux-safe.
//

import Foundation

public enum GitCheckoutBranch {
    /// The branch `repositoryRoot` has checked out, or `nil`.
    public static func read(repositoryRoot: URL) -> String? {
        let dotGit = repositoryRoot.appendingPathComponent(".git")
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dotGit.path, isDirectory: &isDirectory) else {
            return nil
        }
        let gitDir: URL
        if isDirectory.boolValue {
            gitDir = dotGit
        } else {
            guard let pointer = try? String(contentsOf: dotGit, encoding: .utf8),
                  let path = value(of: "gitdir:", in: pointer) else {
                return nil
            }
            gitDir = path.hasPrefix("/") ? URL(fileURLWithPath: path) : repositoryRoot.appendingPathComponent(path)
        }
        guard let head = try? String(contentsOf: gitDir.appendingPathComponent("HEAD"), encoding: .utf8) else {
            return nil
        }
        return branch(head: head)
    }

    /// `feature/x` for `ref: refs/heads/feature/x`; `nil` for a detached HEAD.
    public static func branch(head: String) -> String? {
        guard let ref = value(of: "ref:", in: head), ref.hasPrefix("refs/heads/") else {
            return nil
        }
        let name = String(ref.dropFirst("refs/heads/".count))
        return name.isEmpty ? nil : name
    }

    /// The trimmed text after `prefix` on the first line that starts with it.
    static func value(of prefix: String, in text: String) -> String? {
        for line in text.split(whereSeparator: \.isNewline) where line.hasPrefix(prefix) {
            let value = line.dropFirst(prefix.count).trimmingCharacters(in: .whitespaces)
            return value.isEmpty ? nil : value
        }
        return nil
    }
}
