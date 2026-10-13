//
//  SimPrepCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-prep <platform>` — make the canonical simulator test-ready: boot it on the pinned
//  runtime and wait for the boot to finish. `simctl` only — NO simulator GUI is opened (owner's decision
//  2026-09-19: every `xcodebuild`/`simctl` command boots the device it needs by itself, and the "the
//  visionOS runner only bootstraps against a rendered display" claim was never measured — TC-96). A human
//  who wants to watch opens Device Hub themselves (Xcode ▸ Open Developer Tool ▸ Device Hub).
//
//  It grants no privacy permission any more (TC-128). It used to take `--grant-location <bundle-id>` and
//  run `simctl privacy grant location` right after `sim-erase` — before `armador test` installs the app —
//  and on the 27.0 iOS and visionOS simulators a grant made while the app is not installed is not applied:
//  the first launch still prompts (measured on both, 2026-10-07). The UI tests that depend on location now
//  set it themselves (`resetAuthorizationStatus(for: .location)` + answering the prompt), so there is
//  nothing for the lane to grant.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimPrepCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-prep",
        abstract: "Boot the platform's canonical simulator headless (no GUI) and wait for the boot to finish."
    )

    @Argument(help: "Platform whose canonical simulator to prepare: ios | visionos.")
    var platform: Platform

    func run() async throws {
        // The Xcode first, before anything spawns: the `simctl` that boots the device and the runner
        // that later attaches to it must both be one Xcode's.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        // `bootSimulator` waits for the boot to finish, bounded (`SimulatorBoot`, TC-114).
        let udid = try await AppRunFlow.bootSimulator(platform: platform,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        ArmadorLog.output.info("✓ sim ready: \(udid)")
    }
}
