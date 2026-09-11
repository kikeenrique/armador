//
//  MachineCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador machine [--json]` — print this host's shape (TC-69). The facts were only reachable by
//  starting a test run, which is the wrong place to ask "what machine is this?": Codemagic hands out
//  two different `mac_mini_m2` sizes under one label, and a CI preamble step answers that for the
//  price of nothing. Every read is in-process (`sysctlbyname` / `ProcessInfo`), so there is no
//  shell-out and no Xcode probe — an unset `DEVELOPER_DIR` is reported as unset rather than resolved
//  with `xcode-select -p`.
//
//  `armador test` still prints its one-line worker rendering before each xcodebuild invocation so the
//  shape correlates with that lane's durations in the same log — same `MachineShape`, same text.
//

import ArgumentParser
import ArmadorCore
import Foundation

struct MachineCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "machine",
        abstract: "Print this host's shape: model, chip, cores, RAM, macOS, and the resolved test worker cap."
    )

    @Flag(name: .long, help: "Emit the stable JSON shape instead of aligned key: value lines.")
    var json: Bool = false

    /// The same option `armador test` carries, so "what cap would this lane get?" can be asked for a
    /// lane that overrides it without starting a test run. It used to be read from `TEST_MAX_WORKERS`;
    /// that variable was retired on 2026-09-10 and this command reads no environment knob at all.
    @Option(name: .customLong("max-workers"),
            help: "Report the cap as if `armador test --max-workers <n>` had been passed.")
    var maxWorkers: Int?

    func run() throws {
        let shape = MachineShape.current(maxWorkers: maxWorkers)
        try print(json ? shape.jsonReport() : shape.humanReadable)
    }
}
