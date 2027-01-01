//
//  OneCommandRelease.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador release` decides: who may run it, which tag it releases and which steps are left.
///
/// Pure, so the rules are tested without git, GitHub or a push; the executable's `ReleaseCommand` reads
/// the facts and runs the steps.
public enum OneCommandRelease {
    /// One step of `release`.
    public enum Step: Equatable, Sendable {
        /// Tags `HEAD`, as `armador tag` does.
        case tagHead
        /// Goes on with the release tag that already points at `HEAD`.
        case reuseTag
        /// Pushes the tag, and only the tag.
        case pushTag
        /// Runs what `release-all <tag>` runs.
        case releaseAll
    }

    /// Why a release typed in a terminal has none: to replace redacted values in a task's output mise
    /// reads the output itself and starts the task in a session of its own.
    public static let redactionCause =
        "  Cause: mise.toml loads an env file with `redact = true`, and mise then starts every task with no terminal."
    /// The line an agent session is refused with, or nil when `environment` is not one's: the release
    /// pushes, and only the owner pushes. Claude Code sets `CLAUDECODE` in the commands a session runs.
    ///
    /// - Parameters:
    ///   - environment: The process's environment.
    ///   - subject: What the line names; another command that only the owner runs gives its own name.
    public static func agentSessionRefusal(environment: [String: String], subject: String = "the release") -> String? {
        guard (environment["CLAUDECODE"] ?? "").isEmpty else {
            return "Run \(subject) from the owner's own terminal, not from an agent session."
        }
        return nil
    }

    /// The release tag to go on with, out of those `atHead`; nil when `HEAD` has none and needs one. The
    /// version record is not asked: the version it names may be one nobody tagged.
    ///
    /// - Throws: ``ReleaseTagError/severalAtHead(_:)`` when several point there.
    public static func tagToReuse(atHead: [String]) throws(ReleaseTagError) -> ReleaseTag? {
        guard !atHead.isEmpty else {
            return nil
        }
        return try ReleaseTag.resolve(typed: nil, atHead: atHead, recorded: nil)
    }

    /// The steps left, in order, given whether a release tag is at `HEAD` and that tag's object on GitHub.
    ///
    /// A tag GitHub has is not pushed, even when it is another object than the local one: the release gate
    /// (``ReleaseGate``) then stops the release and says that one of them was moved.
    public static func steps(hasTagAtHead: Bool, remoteTagObject: String?) -> [Step] {
        guard hasTagAtHead else {
            return [.tagHead, .pushTag, .releaseAll]
        }
        return remoteTagObject == nil ? [.reuseTag, .pushTag, .releaseAll] : [.reuseTag, .releaseAll]
    }

    /// The arguments `git` pushes `tag` with: the full ref, so a branch of the same name is never meant.
    public static func pushArguments(tag: String) -> [String] {
        ["push", "origin", "refs/tags/\(tag)"]
    }

    /// The lines a failed push of `tag` stops with.
    ///
    /// - Parameters:
    ///   - tag: The tag that was not pushed.
    ///   - exitCode: git's exit status.
    ///   - hasTerminal: Whether the run has a controlling terminal. Without one ssh cannot ask for a key's
    ///     passphrase and its own output does not say so, so the lines do. They do not name it as the
    ///     cause: git's output does not tell it from a key the server refuses.
    ///   - redactsEnvFiles: Whether the mise configuration redacts a value, which is why a run started in a
    ///     terminal has none (``redactionCause``).
    public static func pushFailureLines(tag: String,
                                        exitCode: Int32,
                                        hasTerminal: Bool,
                                        redactsEnvFiles: Bool = false) -> [String] {
        let lines = [
            "✗ \(tag) was not pushed (git push exited \(exitCode)); nothing was built.",
            "  The tag stays at HEAD: run the same `mise run release` again, and it goes on with that tag.",
            "  Or push it by hand (`git push origin \(tag)`), then run `mise run release`:"
                + " it finds the tag on GitHub and goes on."
        ]
        guard !hasTerminal else {
            return lines
        }
        return lines + [
            "  This run has no terminal, so ssh could not ask for a key's passphrase: unlock the key first (`ssh-add`),",
            "  or push the tag by hand, then run `mise run release`."
        ] + (redactsEnvFiles ? [redactionCause] : [])
    }

    /// Whether the text of a mise configuration asks for a value to be redacted: `redact = true` on a line,
    /// outside a comment.
    public static func redactsEnvFiles(miseConfiguration: String) -> Bool {
        miseConfiguration.split(separator: "\n").contains { line in
            let code = line.split(separator: "#", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
            return code.replacing(" ", with: "").contains("redact=true")
        }
    }

    /// The lines a release is refused with while the Mac's screen is locked, none when it is unlocked or
    /// could not be read (no window-server session, as on CI): the export signs with the login keychain,
    /// which answers nothing while the screen is locked. Checked before the tag, so nothing is left half
    /// done; a screen that locks later still stops the export, and the rerun goes on with the tag.
    public static func lockedScreenRefusal(screenLocked: Bool?) -> [String] {
        guard screenLocked == true else {
            return []
        }
        return [
            "✗ This Mac's screen is locked, so the release cannot sign: the keychain answers"
                + " \"User interaction is not allowed\" and the export fails.",
            "  Unlock this Mac and keep it unlocked until the release ends, then run the same `mise run release`.",
            "  Nothing was tagged or pushed."
        ]
    }

    /// The lines a run with no terminal starts with, before anything is tagged: what cannot happen at the
    /// push, why, and what to do first. A warning, since a key the agent holds needs no question.
    public static func noTerminalLines(redactsEnvFiles: Bool) -> [String] {
        [
            "⚠︎ This run has no terminal, so ssh cannot ask for a key's passphrase when the tag is pushed.",
            redactsEnvFiles
                ? redactionCause
                : "  Cause: not mise's redaction, which mise.toml does not ask for; the run was started with no terminal.",
            "  Unlock the key first (`ssh-add`); with a key that needs no question the push goes through."
        ]
    }
}
