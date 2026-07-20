//
//  UITestCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador uitest visionos <scheme>` — run an XCUITest scheme on the visionOS Simulator with the
//  xrOS force (ADR-0022, replacing `run_uitest_visionos` in xcode-common.sh). XCUITest is the
//  supported visionOS UI-automation path (accessibility-based; AXe can't drive the visionOS sim);
//  iOS UITests run through `armador test` instead — this command exists only for the platform-force
//  edge (see UITestInvocation / ADR-0014 VP1f).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct UITestCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "uitest",
        abstract: "Run an XCUITest scheme on the visionOS Simulator (SUPPORTED_PLATFORMS force, ADR-0014 VP1f)."
    )

    @Argument(help: "Platform: visionos (iOS UITests run through `armador test`).")
    var platform: Platform

    @Argument(help: "The UITest scheme (e.g. Application-UITests).")
    var scheme: String

    func run() throws {
        guard platform == .visionOS else {
            throw ValidationError("`armador uitest` is the visionOS platform-force path — run iOS UITests via `armador test`.")
        }
        let invocation = try UITestInvocation(scheme: scheme,
                                              destination: BuildDestination.resolve(platform))
        try Shell.pipe("tuist",
                       invocation.tuistArguments,
                       into: "xcsift",
                       BuildInvocation.xcsiftArguments)
        print("✓ visionOS XCUITest OK: \(scheme)")
    }
}
