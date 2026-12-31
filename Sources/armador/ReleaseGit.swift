//
//  ReleaseGit.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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

    /// Every local tag's name.
    static func tags() async throws -> [String] {
        try await quiet("git", ["tag", "--list"])
            .split(separator: "\n")
            .map(String.init)
    }

    /// The names of the local tags that point at `HEAD`.
    static func tagsAtHead() async throws -> [String] {
        try await quiet("git", ["tag", "--points-at", "HEAD"])
            .split(separator: "\n")
            .map(String.init)
    }

    /// The local tags that point at `HEAD` and name a release's version; any other tag there is left out.
    static func releaseTagsAtHead() async throws -> [String] {
        try await tagsAtHead().filter { ReleaseVersion(tag: $0) != nil }
    }

    /// The commit of each local release tag that names one of `builds`, by the tag's name.
    static func releaseTags(ofBuilds builds: Set<String>) async throws -> [String: String] {
        let names = try await tags()
            .filter { name in ReleaseVersion(tag: name).map { builds.contains($0.build) } ?? false }
        var commits: [String: String] = [:]
        for name in names {
            commits[name] = await tagCommit(name)
        }
        return commits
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
            try CheckFailure.stop(["Can't release \(tag):"] + problems.map { "  • \($0)" })
        }
        ArmadorLog.output.info("✓ \(tag) is pushed and HEAD is its commit")
    }

    /// Pushes `tag` alone to `origin`, once nothing but the missing push stops its release. The one push
    /// armador makes, and only `release` calls it, which refuses an agent session. git and ssh ask for what
    /// they need, a key's passphrase for one, on the run's controlling terminal; a run that has none gets no
    /// question, only the failed push, so the failure says so.
    static func push(tag: String) async throws {
        let problems = try await ReleaseGate.problemsBeforePush(tag: tag, state: state(tag: tag))
        guard problems.isEmpty else {
            try CheckFailure.stop(["Can't release \(tag), so it was not pushed:"] + problems.map { "  • \($0)" })
        }
        do {
            try await Shell.run("git", OneCommandRelease.pushArguments(tag: tag))
        } catch let error as CommandError {
            try CheckFailure.stop(OneCommandRelease.pushFailureLines(tag: tag,
                                                                     exitCode: error.exitCode,
                                                                     hasTerminal: ControllingTerminal.isPresent,
                                                                     redactsEnvFiles: redactsEnvFiles()))
        }
        ArmadorLog.output.info("✓ pushed \(tag)")
    }

    /// Whether the checkout's `mise.toml` redacts a value (`OneCommandRelease.redactsEnvFiles`); false when
    /// there is none to read. The release runs from the checkout's root, where mise starts its task.
    static func redactsEnvFiles() -> Bool {
        let configuration = (try? String(contentsOfFile: "mise.toml", encoding: .utf8)) ?? ""
        return OneCommandRelease.redactsEnvFiles(miseConfiguration: configuration)
    }

    /// Says at once, before anything is tagged, that the run has no terminal and why, so the log of a push
    /// that then fails already holds the cause.
    static func warnWithoutTerminal() {
        guard !ControllingTerminal.isPresent else {
            return
        }
        for line in OneCommandRelease.noTerminalLines(redactsEnvFiles: redactsEnvFiles()) {
            ArmadorLog.output.warning("\(line)")
        }
    }

    private static func quiet(_ executable: String, _ arguments: [String]) async throws -> String {
        try await Shell.run(executable, arguments, echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
