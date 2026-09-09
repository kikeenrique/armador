//
//  CollectorClassifier.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which of xcodebuild's descendants mean "silence is a COLLECTION, not a hang" (TC-72).
//
//  The 2026-09-08 iOS UI red is the whole reason this exists. A runner launch was denied on one of
//  four clones; xcodebuild answered the failure by spawning its OWN diagnostic collector —
//  `simctl diagnose -l -b --timeout=600 --log-option=--last --log-option=4m --output=<xcresult>/…
//  --udid=<four clones>` — and printed nothing while it ran. The watchdog's 300 s testing arm sits
//  BELOW that collector's own 600 s bound, so it was guaranteed to kill the collection and destroy the
//  per-clone `log show` output that names SpringBoard's reason for the denial. The silence was real;
//  the conclusion drawn from it was wrong.
//
//  So the policy is: a live, known, self-bounded collector under the xcodebuild pid counts as activity
//  — up to ``InactivityWatchdogPlan/collectorTimeout``, past which the collector has overrun its own
//  bound and the kill proceeds anyway with a cause line that says which one it was.
//
//  Pure: the keyword set and the choice of which descendant to report are decided here. Running `ps`
//  is the command layer's — see `DescendantScan` in the `armador` target.
//

import Foundation

/// Recognises the long-running, self-bounded diagnostic collectors xcodebuild spawns.
public enum CollectorClassifier {
    /// Command-line substrings that name a collector, matched case-insensitively.
    ///
    /// Every entry is a tool that reads logs and exits on its own: `simctl diagnose` (bounded by its
    /// own `--timeout`), the two `log` subcommands it and Xcode use per device, `sysdiagnose`, and
    /// `xcresulttool`, which xcodebuild runs to finish a result bundle. Deliberately NOT here:
    /// `xctest`, `testmanagerd`, `launchd_sim` — those are the processes a hang lives in, and treating
    /// them as activity would disarm the watchdog completely.
    public static let collectorKeywords = [
        "simctl diagnose",
        "log collect",
        "log show",
        "sysdiagnose",
        "xcresulttool"
    ]

    /// How much of a collector's command line the deferral line quotes before eliding it.
    public static let commandLimit = 96

    /// The collector this command line is, or `nil` when it is not one.
    public static func kind(of command: String) -> String? {
        let lowered = command.lowercased()
        return collectorKeywords.first { lowered.contains($0) }
    }

    /// The collector to report out of a set of descendants: the **oldest**, because it is the one whose
    /// own bound the deferral ceiling is being compared against.
    public static func collector(among rows: [ProcessRow]) -> ProcessRow? {
        rows.filter { kind(of: $0.command) != nil }.max { $0.elapsed < $1.elapsed }
    }

    /// Collapse a command line to one quotable line, elided at ``commandLimit``. `simctl diagnose`'s
    /// real argv runs past 400 columns (four `--udid=` and an `--output=` inside the result bundle).
    public static func condense(_ command: String) -> String {
        let collapsed = command.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard collapsed.count > commandLimit else {
            return collapsed
        }
        return collapsed.prefix(commandLimit) + "…"
    }
}
