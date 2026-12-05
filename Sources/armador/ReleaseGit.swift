//
//  ReleaseGit.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The git and GitHub facts a release reads (`ReleaseGate`). GitHub is asked through `gh` (HTTPS, its
//  own login), never over SSH: an SSH key's passphrase needs a terminal, which a script or an agent
//  does not have.
//

import ArgumentParser
import Foundation
import Logging
import ReleaseCore

enum ReleaseGit {
    static func head() async throws -> String {
        try await quiet("git", ["rev-parse", "HEAD"])
    }

    /// The commit `tag` points at, nil when there is no such local tag.
    static func tagCommit(_ tag: String) async -> String? {
        try? await quiet("git", ["rev-list", "-n", "1", "refs/tags/\(tag)"])
    }

    /// The tag's own object (an annotated tag's), as GitHub's ref reports it.
    static func tagObject(_ tag: String) async -> String? {
        try? await quiet("git", ["rev-parse", "refs/tags/\(tag)"])
    }

    /// Tracked files with uncommitted changes.
    static func uncommitted() async throws -> [String] {
        try await quiet("git", ["status", "--porcelain", "--untracked-files=no"])
            .split(separator: "\n")
            .map(String.init)
    }

    /// The tag's object on GitHub; nil when GitHub does not have it. Any other failure (no login, no
    /// network) is thrown, not read as a missing tag.
    static func remoteTagObject(_ tag: String) async throws -> String? {
        do {
            let object = try await quiet("gh", ["api", "repos/{owner}/{repo}/git/ref/tags/\(tag)", "--jq", ".object.sha"])
            return object.isEmpty ? nil : object
        } catch let error as CommandError where error.output.contains("Not Found") || error.output.contains("HTTP 404") {
            return nil
        }
    }

    static func state(tag: String) async throws -> ReleaseGate.State {
        try await ReleaseGate.State(
            tagCommit: tagCommit(tag),
            head: head(),
            uncommitted: uncommitted(),
            remoteTagObject: remoteTagObject(tag),
            localTagObject: tagObject(tag)
        )
    }

    /// Stops the release with every problem listed, or returns.
    static func requireReleasable(tag: String) async throws {
        let problems = try await ReleaseGate.problems(tag: tag, state: state(tag: tag))
        guard problems.isEmpty else {
            throw ValidationError("Can't release \(tag):\n" + problems.map { "  • \($0)" }.joined(separator: "\n"))
        }
        ArmadorLog.output.info("✓ \(tag) is pushed and HEAD is its commit")
    }

    private static func quiet(_ executable: String, _ arguments: [String]) async throws -> String {
        try await Shell.run(executable, arguments, echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
