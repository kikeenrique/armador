//
//  BuildCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build <platform> [scheme]` — the build family's Swift home (ADR-0022), replacing the
//  build / build-macos / build-visionos shell tasks with one argument-style command (no privileged
//  platform, uniform default scheme). Destinations come from mise [env] (DEST_*); output goes through
//  xcsift like every build task before it.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct BuildCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build",
        abstract: "Build a scheme for one platform's canonical destination (tuist xcodebuild | xcsift)."
    )

    @Argument(help: "Platform to build for: ios | macos | visionos.")
    var platform: Platform

    @Argument(help: "Scheme to build (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    func run() throws {
        let layout = ReleaseLayout.fromEnvironment()
        // DEST_* names this worktree's own device (TASK-0025); xcodebuild fails to resolve a
        // -destination whose device doesn't exist, so create it first (no-op once it does).
        try SimulatorEnsure.udid(for: platform, environment: ProcessInfo.processInfo.environment)
        let invocation = try BuildInvocation(
            scheme: scheme,
            destination: BuildDestination.resolve(platform),
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName)
        )

        try Shell.pipe("tuist",
                       invocation.tuistArguments,
                       into: "xcsift",
                       BuildInvocation.xcsiftArguments)
        print("✓ build OK: \(platform.rawValue) \(scheme)")
    }
}
