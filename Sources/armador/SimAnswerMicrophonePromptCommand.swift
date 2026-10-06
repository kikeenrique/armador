//
//  SimAnswerMicrophonePromptCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-answer-microphone-prompt [--timeout <s>] [--keep-watching] [--dry-run]` — press "Allow" on
//  the macOS prompt "Allow "SimulatorTrampoline.xpc" to access your microphone?" that a visionOS simulator
//  boot raises on a host where that access is undecided; until it is answered the simulator's backboardd
//  aborts in a loop (gotchas § the visionOS simulator's backboardd aborts in a loop …).
//
//  A CI EXPERIMENT the owner authorized for TC-123, pending Codemagic's image fix: it automates the answer
//  to a macOS privacy consent prompt, which Apple may ignore or block. It uses the Accessibility API
//  (`AXUIElement`), not AppleScript / System Events, which would need an Apple Events permission on top.
//  It needs Accessibility permission itself (`AXIsProcessTrusted()`); without it every read fails and the
//  run says so, but it keeps polling, because a grant made later (`sim-grant-microphone --apply`) can take
//  effect while it runs. It presses only a button titled "Allow" (or "OK") in a window whose texts name
//  both `SimulatorTrampoline` and `microphone` (`MicrophonePromptMatcher`), never anything else.
//  The last line is `clicker: pressed N | none | untrusted`. It exits 0 whatever it found: the
//  simulator's own health is the verdict, not this command.
//  macOS only; the OS calls sit behind `#if os(macOS)` so the package still compiles on Linux.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimAnswerMicrophonePromptCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-answer-microphone-prompt",
        abstract: "Press Allow on the simulator's macOS microphone prompt (CI experiment, TC-123)."
    )

    @Option(name: .customLong("timeout"), help: "Seconds to watch before giving up (default 600).")
    var timeout = 600

    @Flag(name: .customLong("keep-watching"),
          help: "Keep watching after a press until --timeout (a later boot can raise the prompt again).")
    var keepWatching = false

    @Flag(name: .customLong("dry-run"), help: "Find and log matching windows but never press anything.")
    var dryRun = false

    func run() throws {
        guard timeout > 0 else {
            throw MicrophonePromptError.invalidTimeout(timeout)
        }
        #if os(macOS)
            ArmadorLog.output.info("""
            ▶ sim-answer-microphone-prompt: watching \(MicrophonePromptMatcher.hostBundleIdentifiers.joined(separator: ", ")) \
            for \(timeout) s\(keepWatching ? ", keep watching after a press" : "")\(dryRun ? ", DRY RUN (never presses)" : "")
            """)
            var watcher = MicrophonePromptWatcher(dryRun: dryRun, keepWatching: keepWatching)
            let outcome = watcher.watch(until: Date().addingTimeInterval(TimeInterval(timeout)))
            ArmadorLog.output.info("clicker: \(outcome.token)")
        #else
            throw MicrophonePromptError.unsupportedHost
        #endif
    }
}
