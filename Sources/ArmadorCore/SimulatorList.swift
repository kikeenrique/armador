//
//  SimulatorList.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Device resolution for the run/shot tasks (from mise/lib/sim-version.sh `sim_udid_for`): the UDID of
//  a named device on the PINNED `SIM_OS_VERSION` runtime — so installs land on the pinned runtime, not
//  whichever same-named device is booted on a newer one (e.g. the 27.0 Apple Vision Pro). `simctl list
//  devices` groups output under `-- <platform> <version> --` headers (a runtime-identifier filter
//  argument does not work), so the parse scopes to that section. Device names and the runtime version
//  stay the mise `[env]` single source of truth (SIM_DEVICE_IOS / SIM_DEVICE_VISIONOS /
//  SIM_OS_VERSION). Parsing is pure and unit-testable.
//

import Foundation
import ReleaseCore

public enum SimulatorList {
    /// The mise `[env]` variable holding a platform's canonical simulator device name (nil for macOS —
    /// no simulator).
    public static func deviceEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "SIM_DEVICE_IOS"
        case .visionOS:
            "SIM_DEVICE_VISIONOS"
        case .macOS:
            nil
        }
    }

    /// The platform heading `simctl list devices` groups under (`-- iOS 26.5 --`).
    public static func listHeading(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "iOS"
        case .visionOS:
            "visionOS"
        case .macOS:
            nil
        }
    }

    /// The UDID of `device` in the `-- <heading> <osVersion> --` section of `simctl list devices
    /// available` output, or nil if that device/runtime pair doesn't exist.
    public static func udid(ofDevice device: String,
                            heading: String,
                            osVersion: String,
                            inListOutput output: String) -> String? {
        var inSection = false
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("-- ") {
                inSection = line.hasPrefix("-- \(heading) \(osVersion) --")
                continue
            }
            guard inSection, line.contains("\(device) (") else {
                continue
            }
            if let range = line.range(of: "[0-9A-F-]{36}", options: .regularExpression) {
                return String(line[range])
            }
        }
        return nil
    }
}
