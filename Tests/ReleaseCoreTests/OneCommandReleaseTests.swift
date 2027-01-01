//
//  OneCommandReleaseTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ReleaseCore

/// Who may run `armador release`, which tag it releases and which steps are left.
@Suite("OneCommandRelease")
struct OneCommandReleaseTests {
    private let tag = "v2026.11.100_2611071307"

    @Test("an agent session is refused, in one line that says where the release is run")
    func agentSession() {
        // Given: the environment Claude Code gives the commands of a session.
        let environment = ["PATH": "/usr/bin", "CLAUDECODE": "1"]

        // When / Then: the refusal is one line.
        #expect(OneCommandRelease.agentSessionRefusal(environment: environment)
            == "Run the release from the owner's own terminal, not from an agent session.")

        // And: another command only the owner runs is refused by the same rule, under its own name.
        #expect(OneCommandRelease.agentSessionRefusal(environment: environment, subject: "`game-center --apply`")
            == "Run `game-center --apply` from the owner's own terminal, not from an agent session.")
    }

    @Test("the owner's terminal is not refused, with the variable unset or empty",
          arguments: [["PATH": "/usr/bin"], ["CLAUDECODE": ""]])
    func ownersTerminal(environment: [String: String]) {
        // Given / When / Then: no agent session, no refusal.
        #expect(OneCommandRelease.agentSessionRefusal(environment: environment) == nil)
    }

    @Test("a HEAD with no release tag is tagged, the tag is pushed, then the release runs")
    func freshHead() throws {
        // Given: no release tag at HEAD.
        let reused = try OneCommandRelease.tagToReuse(atHead: [])

        // When: the steps are planned.
        let steps = OneCommandRelease.steps(hasTagAtHead: reused != nil, remoteTagObject: nil)

        // Then: every step runs, in order.
        #expect(reused == nil)
        #expect(steps == [.tagHead, .pushTag, .releaseAll])
    }

    @Test("a tag at HEAD that GitHub does not have is reused and pushed")
    func taggedNotPushed() throws {
        // Given: a run that stopped at the push.
        let reused = try OneCommandRelease.tagToReuse(atHead: [tag])

        // When: it is run again.
        let steps = OneCommandRelease.steps(hasTagAtHead: reused != nil, remoteTagObject: nil)

        // Then: it goes on with that tag and makes no other.
        #expect(reused?.name == tag)
        #expect(steps == [.reuseTag, .pushTag, .releaseAll])
    }

    @Test("a tag at HEAD that GitHub has is not pushed again")
    func taggedAndPushed() throws {
        // Given: a run that stopped after the push.
        let reused = try OneCommandRelease.tagToReuse(atHead: [tag])

        // When: it is run again.
        let steps = OneCommandRelease.steps(hasTagAtHead: reused != nil, remoteTagObject: "obj")

        // Then: only the release is left.
        #expect(steps == [.reuseTag, .releaseAll])
    }

    @Test("several release tags at HEAD are refused, naming the command that takes one")
    func severalTags() {
        // Given / When: two release tags at HEAD.
        let error = #expect(throws: ReleaseTagError.self) {
            try OneCommandRelease.tagToReuse(atHead: [tag, "v2026.11.100_2611071542"])
        }

        // Then: which one is meant is the person's to say.
        #expect(error?.description.hasSuffix("type the one to release, `mise run release-all <tag>`.") == true)
    }

    @Test("the push names the tag's full ref and nothing else, and a failed one says what to run again")
    func push() {
        // Given / When: the push of a tag, and the lines of one that failed.
        let arguments = OneCommandRelease.pushArguments(tag: tag)
        let failure = OneCommandRelease.pushFailureLines(tag: tag, exitCode: 128, hasTerminal: true)

        // Then: no branch is pushed, and a rerun goes on with the tag.
        #expect(arguments == ["push", "origin", "refs/tags/v2026.11.100_2611071307"])
        #expect(failure == [
            "✗ v2026.11.100_2611071307 was not pushed (git push exited 128); nothing was built.",
            "  The tag stays at HEAD: run the same `mise run release` again, and it goes on with that tag.",
            "  Or push it by hand (`git push origin v2026.11.100_2611071307`), then run `mise run release`:"
                + " it finds the tag on GitHub and goes on."
        ])
    }

    @Test("a push that failed with no terminal also says that ssh could not ask for a passphrase")
    func pushWithoutTerminal() {
        // Given: the lines of a push that failed in a run with a terminal.
        let withTerminal = OneCommandRelease.pushFailureLines(tag: tag, exitCode: 128, hasTerminal: true)

        // When: the same push fails in a run with none.
        let failure = OneCommandRelease.pushFailureLines(tag: tag, exitCode: 128, hasTerminal: false)

        // Then: the same lines, then what ssh could not do and the two ways on.
        #expect(failure == withTerminal + [
            "  This run has no terminal, so ssh could not ask for a key's passphrase: unlock the key first (`ssh-add`),",
            "  or push the tag by hand, then run `mise run release`."
        ])
    }

    @Test("a push that failed with no terminal names mise's redaction when the configuration has it")
    func pushWithoutTerminalUnderRedaction() {
        // Given: the lines of a push that failed in a run with no terminal.
        let plain = OneCommandRelease.pushFailureLines(tag: tag, exitCode: 128, hasTerminal: false)

        // When: the same push fails where mise redacts an env file.
        let failure = OneCommandRelease.pushFailureLines(tag: tag, exitCode: 128, hasTerminal: false, redactsEnvFiles: true)

        // Then: the same lines, then the cause.
        #expect(failure == plain + [OneCommandRelease.redactionCause])
    }

    @Test("a run with no terminal is told so before anything is tagged, with the cause when it is mise's redaction")
    func noTerminalAtStart() {
        // Given / When: the lines for a run with no terminal, with and without a redacted env file.
        let redacted = OneCommandRelease.noTerminalLines(redactsEnvFiles: true)
        let other = OneCommandRelease.noTerminalLines(redactsEnvFiles: false)

        // Then: both say what cannot happen and what to do first, and each names its cause.
        #expect(redacted == [
            "⚠︎ This run has no terminal, so ssh cannot ask for a key's passphrase when the tag is pushed.",
            OneCommandRelease.redactionCause,
            "  Unlock the key first (`ssh-add`); with a key that needs no question the push goes through."
        ])
        #expect(other == [
            "⚠︎ This run has no terminal, so ssh cannot ask for a key's passphrase when the tag is pushed.",
            "  Cause: not mise's redaction, which mise.toml does not ask for; the run was started with no terminal.",
            "  Unlock the key first (`ssh-add`); with a key that needs no question the push goes through."
        ])
        #expect(OneCommandRelease.redactionCause
            == "  Cause: mise.toml loads an env file with `redact = true`, and mise then starts every task with no terminal.")
    }

    @Test("a locked screen stops the release before anything is tagged; an unlocked or unread one does not")
    func lockedScreen() {
        // Given / When: the refusal for a locked screen, an unlocked one and one that could not be read.
        let locked = OneCommandRelease.lockedScreenRefusal(screenLocked: true)
        let unlocked = OneCommandRelease.lockedScreenRefusal(screenLocked: false)
        let unread = OneCommandRelease.lockedScreenRefusal(screenLocked: nil)

        // Then: only the locked one is refused, with why and what to do, and that nothing was tagged.
        #expect(locked == [
            "✗ This Mac's screen is locked, so the release cannot sign: the keychain answers"
                + " \"User interaction is not allowed\" and the export fails.",
            "  Unlock this Mac and keep it unlocked until the release ends, then run the same `mise run release`.",
            "  Nothing was tagged or pushed."
        ])
        #expect(unlocked.isEmpty)
        #expect(unread.isEmpty)
    }

    @Test("a mise configuration redacts when a line that is not a comment sets redact to true",
          arguments: [
              ("_.file = [{ path = \".env\", redact = true }]", true),
              ("[env]\nTOKEN = { value = \"x\", redact=true }", true),
              ("_.file = [{ path = \".env\", redact = false }]", false),
              ("# _.file = [{ path = \".env\", redact = true }]", false),
              ("_.file = \".env\"  # redact = true would take the terminal", false),
              ("", false)
          ])
    func redaction(configuration: String, expected: Bool) {
        // Given / When / Then: the text of a mise.toml and whether it redacts.
        #expect(OneCommandRelease.redactsEnvFiles(miseConfiguration: configuration) == expected)
    }
}
