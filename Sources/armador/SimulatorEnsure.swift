//
//  SimulatorEnsure.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Makes the canonical simulator EXIST (TASK-0025). Device names are derived per worktree in
//  mise.toml `[env]` — `iPhone 17 Pro (exampleapp-1-first)` — so parallel agent sessions stop sharing
//  one device (a co-running `sim-erase` wiping another session's state, test clones and installs
//  crossing sessions, lane measurements contaminating each other). The price of a derived name is
//  that the device may simply not be there, so every arm that targets a simulator calls this first:
//  it creates the device from `SIM_DEVICE_TYPE_*` on the pinned `SIM_OS_VERSION` runtime when
//  missing, and is a fast no-op (one `simctl list`) once it exists. It never creates a SECOND device
//  with the name (TC-80): a miss is re-checked without the `available` filter, and a same-named
//  device that exists but is unavailable — or two devices sharing the name — is a loud error.
//
//  Called from the arms, not from the mise tasks: `armador` is the single chokepoint for build/test
//  (ADR-0022), so a new task shim can't forget the preamble. CI gets it for the same reason — one
//  checkout per runner means no contention there, but the create runs once per VM and costs nothing
//  after that.
//
//  It is also where the `-destination` comes from (``destination(for:environment:)``, TC-70): the
//  device it just resolved or created is identified BY UDID from here on, so nothing downstream can
//  be defeated by a second device sharing the name.
//
//  Byte-neutral for the snapshot corpus by construction: the created device is the same device TYPE
//  on the same runtime as before (same model, same @3x scale, same insets) — only the name differs,
//  and nothing renders the name.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

enum SimulatorEnsure {
    /// The UDID of `platform`'s canonical simulator, creating the device if it doesn't exist yet.
    /// Returns nil for macOS (no simulator — the host is the destination). Idempotent.
    @discardableResult
    static func udid(for platform: Platform,
                     environment: [String: String],
                     announceNoOp: Bool = false) async throws -> String? {
        guard platform != .macOS else {
            return nil
        }
        let target = try SimulatorList.target(for: platform, environment: environment)

        // TC-80: the `available` list is the fast path; a miss there is re-checked UNFILTERED before
        // anything is created, and a duplicate or unavailable same-named device fails loudly
        // (`SimulatorEnsurePlan`) instead of `simctl create` silently adding a second one.
        var decision = try await SimulatorEnsurePlan.decide(device: target.device,
                                                            availableDevices: listDevices(target, filter: ["available"]))
        if decision == .recheckUnfiltered {
            decision = try await SimulatorEnsurePlan.decideAfterRecheck(device: target.device,
                                                                        allDevices: listDevices(target, filter: []))
        }

        switch decision {
        case let .use(existing):
            if announceNoOp {
                ArmadorLog.output.info("✓ sim present: \(target.device) (\(target.heading) \(target.osVersion), \(existing))")
            }
            return existing
        case .create:
            return try await create(target)
        case .recheckUnfiltered:
            // Unreachable: `decideAfterRecheck` never asks for another re-check.
            throw ValidationError("internal: SimulatorEnsurePlan asked for a second unfiltered re-check")
        }
    }

    /// The pinned-runtime section of `simctl list devices [filter…]`, parsed.
    private static func listDevices(_ target: SimulatorTarget, filter: [String]) async throws -> [SimulatorDevice] {
        let output = try await Shell.run("xcrun", ["simctl", "list", "devices"] + filter, echo: false, stream: false)
        return SimulatorList.devices(heading: target.heading, osVersion: target.osVersion, inListOutput: output)
    }

    /// The `-destination` to build/test `platform` on, plus the simulator UDID behind it (nil for
    /// macOS). Ensures the device exists first, so the destination is composed from a UDID that is
    /// known to be there — see ``BuildDestination`` for why simulators are addressed by UDID and not
    /// by name (TC-70).
    ///
    /// Announces the resolved destination ONCE per run, beside the device name: a CI log then states
    /// exactly which device the suite ran on, which the `iPhone 17 Pro (clone)` duplicate (Codemagic
    /// build `6a9c056f3cf4759eab7d9143`) could previously only be reconstructed from by inference.
    static func destination(for platform: Platform,
                            environment: [String: String]) async throws -> (destination: String, udid: String?) {
        let resolved = try await udid(for: platform, environment: environment)
        let destination = try BuildDestination.resolve(platform,
                                                       simulatorUDID: resolved,
                                                       environment: environment)
        if let device = try? SimulatorList.target(for: platform, environment: environment).device {
            ArmadorLog.output.info("→ \(platform.rawValue) destination: \(destination) — \(device)")
        } else {
            ArmadorLog.output.info("→ \(platform.rawValue) destination: \(destination)")
        }
        return (destination, resolved)
    }

    /// `simctl create <name> <device-type-id> <runtime-id>`. Both identifiers are read off `simctl
    /// list` rather than composed: a display name is not an identifier (`Apple Vision Pro` →
    /// `Apple-Vision-Pro-4K`, and visionOS runtimes are still `xrOS-*`).
    private static func create(_ target: SimulatorTarget) async throws -> String {
        let deviceTypes = try await Shell.run("xcrun", ["simctl", "list", "devicetypes"], echo: false, stream: false)
        guard let deviceTypeID = SimulatorList.deviceTypeIdentifier(named: target.deviceType,
                                                                    inDeviceTypesOutput: deviceTypes) else {
            throw ValidationError("""
            no simulator device type named '\(target.deviceType)' \
            (SIM_DEVICE_TYPE_\(target.heading.uppercased()) in mise.toml [env]) — \
            `xcrun simctl list devicetypes` lists the installed models
            """)
        }

        let runtimes = try await Shell.run("xcrun", ["simctl", "list", "runtimes", "available"], echo: false, stream: false)
        guard let runtimeID = SimulatorList.runtimeIdentifier(heading: target.heading,
                                                              osVersion: target.osVersion,
                                                              inRuntimesOutput: runtimes) else {
            throw ValidationError("""
            no \(target.heading) \(target.osVersion) simulator runtime installed \
            (SIM_OS_VERSION in mise.toml [env]) — install it in Xcode ▸ Settings ▸ Components
            """)
        }

        let create = ["simctl", "create", target.device, deviceTypeID, runtimeID]
        let created = try await Shell.run("xcrun", create, echo: false, stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        ArmadorLog.output
            .info("✓ sim created: \(target.device) — \(target.deviceType) on \(target.heading) \(target.osVersion) (\(created))")
        return created
    }
}
