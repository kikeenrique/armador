//
//  MacUITestPreflight+Refusal.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

public extension MacUITestPreflight {
    /// EX_TEMPFAIL from sysexits(3): the Mac's state, not the command line or the code, failed, and the
    /// same command succeeds once the Mac is unlocked and awake and the left-over runners are ended.
    static let refusedExitCode: Int32 = 75

    /// The line `armador test-preflight` prints where there is no window server to read, so its exit 0
    /// is not taken for a Mac that was found ready.
    static let nothingReadLine = "preflight: this platform has no window server, so the console, the screen lock and the "
        + "displays were not read; macOS UI tests run only on a Mac"

    /// The verdicts that refuse the run, in the order given; a check with no verdict refuses nothing.
    static func stops(in verdicts: [MacUITestPreflightVerdict?]) -> [MacUITestPreflightVerdict] {
        verdicts.compactMap(\.self).filter { !$0.proceeds }
    }

    /// The preflight's exit status over `verdicts`: ``refusedExitCode`` when one of them refuses the
    /// run, else 0, a warning included.
    static func exitCode(for verdicts: [MacUITestPreflightVerdict?]) -> Int32 {
        stops(in: verdicts).isEmpty ? 0 : refusedExitCode
    }
}
