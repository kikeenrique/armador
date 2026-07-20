//
//  UITestInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The visionOS XCUITest force (from mise/lib/xcode-common.sh `run_uitest_visionos`): Tuist 4.200.5
//  rejects a `uiTests` + visionOS *target*, so the UITest targets are declared iOS-only and forced
//  onto xrOS at test time via SUPPORTED_PLATFORMS + TARGETED_DEVICE_FAMILY (7 = Apple Vision alongside
//  1,2 = iPhone/iPad; without it the visionOS build warns the family is incompatible). Shared by
//  test-uitests-visionos + test-uitests-3d-visionos, which differ only by scheme. See ADR-0014 (VP1f).
//

public struct UITestInvocation: Sendable {
    public let scheme: String
    public let destination: String

    public var tuistArguments: [String] {
        [
            "xcodebuild", "test",
            "-scheme", scheme,
            "-destination", destination,
            "SUPPORTED_PLATFORMS=xrsimulator xros iphonesimulator iphoneos",
            "TARGETED_DEVICE_FAMILY=1,2,7"
        ]
    }

    public init(scheme: String, destination: String) {
        self.scheme = scheme
        self.destination = destination
    }
}
