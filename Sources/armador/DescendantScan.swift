//
//  DescendantScan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `ps`-running half of ``CollectorClassifier`` (TC-72): ask the host what xcodebuild's process
//  tree is doing, so the watchdog can tell a hang from a collection before it kills a lane.
//
//  One `ps -Ao` read, parsed and filtered by `ArmadorCore`; nothing here decides anything. It runs on
//  the watchdog's poll queue and ONLY once silence has already reached the threshold, so a healthy run
//  never pays for it. Timed out for the same reason every host-diagnostics capture is: the host this
//  runs on is by definition one where something is wedged.
//

import ArmadorCore
import Foundation
import ReleaseCore

enum DescendantScan {
    /// Seconds the `ps` read may take. Short: it is a local, non-simulator call, and a scan that
    /// blocks would delay the very kill it is meant to inform.
    static let timeout: TimeInterval = 10

    /// The known collector running under `pid`, or `nil` when the tree holds none (or `ps` failed —
    /// an unreadable process table must never be the reason a hang is treated as activity).
    static func collector(under pid: Int32) -> ProcessRow? {
        guard let output = try? Shell.run("ps",
                                          ProcessRow.listArguments,
                                          echo: false,
                                          stream: false,
                                          timeout: timeout) else {
            return nil
        }
        let descendants = ProcessRow.descendants(of: pid, in: ProcessRow.parse(output))
        return CollectorClassifier.collector(among: descendants)
    }
}
