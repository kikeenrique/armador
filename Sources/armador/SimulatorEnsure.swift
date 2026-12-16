//
//  SimulatorEnsure.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Makes this worktree's simulator exist, and is where every simulator `-destination` comes from.
///
/// Device names derive from the checkout, so the device may not be there yet: every arm that targets a
/// simulator calls this first, which creates it from `SIM_DEVICE_TYPE_*` on the pinned runtime or is a
/// one-`simctl list` no-op. It never creates a second device of the same name. Called from the arms,
/// not the task shims, so no shim can forget it (testing-strategy.md § Simulator identity — one device
/// per worktree).
enum SimulatorEnsure {
    /// A watch's companion phone, ensured: its simulator, where the choice came from, and its UDID.
    struct Companion {
        let target: SimulatorTarget
        let source: WatchCompanion.Source
        let udid: String
    }

    /// The UDID of `platform`'s canonical simulator, creating the device if it doesn't exist yet.
    /// Returns nil for macOS (no simulator — the host is the destination). For watchOS it also ensures
    /// the companion phone and pairs the two once. Idempotent.
    @discardableResult
    static func udid(for platform: Platform,
                     environment: [String: String],
                     announceNoOp: Bool = false) async throws -> String? {
        guard platform != .macOS else {
            return nil
        }
        let target = try SimulatorList.target(for: platform, environment: environment)
        guard platform == .watchOS else {
            return try await udid(of: target, announceNoOp: announceNoOp)
        }
        // Read before anything is created, so a refused pair leaves no new device behind.
        let (phoneTarget, _) = try WatchCompanion.target(environment: environment)
        let steps = try await SimulatorWatchEnsurePlan.steps(watchUDID: existingUDID(of: target),
                                                             phoneUDID: existingUDID(of: phoneTarget),
                                                             pairs: listPairs())
        var phone: Companion?
        var watch: String?
        for step in steps {
            switch step {
            case let .refuse(pair):
                throw ValidationError(SimulatorPairDecision.foreignPair(pair)
                    .refusal(watch: target.device, phone: phoneTarget.device) ?? "")
            case .ensurePhone:
                phone = try await companion(environment: environment, announceNoOp: announceNoOp)
            case .ensureWatch:
                watch = try await udid(of: target, announceNoOp: announceNoOp)
            case .pair:
                guard let phone, let watch else {
                    throw ValidationError("internal: SimulatorWatchEnsurePlan pairs before both devices exist")
                }
                try await pair(
                    watch: (target.device, watch),
                    phone: (phone.target.device, phone.udid),
                    announceNoOp: announceNoOp
                )
            }
        }
        return watch
    }

    /// The UDID of the device `target` names when it exists, never creating it.
    private static func existingUDID(of target: SimulatorTarget) async throws -> String? {
        try await listDevices(target, filter: ["available"]).first { $0.name == target.device }?.udid
    }

    /// `simctl list pairs -j`, parsed.
    private static func listPairs() async throws -> [SimulatorPair] {
        let listing = try await Shell.run("xcrun", ["simctl", "list", "pairs", "-j"], echo: false, stream: false)
        do {
            return try SimulatorPair.pairs(inListOutput: listing)
        } catch {
            throw ValidationError("`xcrun simctl list pairs -j` printed no pair listing armador can read: \(error)")
        }
    }

    /// The watch's companion phone (``WatchCompanion``), created if it does not exist yet; idempotent.
    static func companion(environment: [String: String],
                          announceNoOp: Bool = false) async throws -> Companion {
        let (target, source) = try WatchCompanion.target(environment: environment)
        return try await Companion(target: target, source: source, udid: udid(of: target, announceNoOp: announceNoOp))
    }

    /// Pairs the watch with the phone unless they already are; refuses a watch paired with another
    /// phone (``SimulatorPairDecision``) and never unpairs.
    private static func pair(watch: (name: String, udid: String),
                             phone: (name: String, udid: String),
                             announceNoOp: Bool) async throws {
        let decision = try await SimulatorPairDecision.decide(watchUDID: watch.udid, phoneUDID: phone.udid, pairs: listPairs())
        switch decision {
        case let .paired(pairUDID):
            if announceNoOp {
                ArmadorLog.output.info("✓ sim pair present: \(watch.name) ↔ \(phone.name) (\(pairUDID))")
            }
        case .pairNeeded:
            let pairUDID = try await Shell.run("xcrun", ["simctl", "pair", watch.udid, phone.udid], echo: false, stream: false)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            ArmadorLog.output.info("✓ sim paired: \(watch.name) ↔ \(phone.name) (\(pairUDID))")
        case .foreignPair:
            throw ValidationError(decision.refusal(watch: watch.name, phone: phone.name) ?? "")
        }
    }

    /// The UDID of the simulator `target` names, creating it if it doesn't exist yet. Idempotent.
    private static func udid(of target: SimulatorTarget, announceNoOp: Bool) async throws -> String {
        // A miss in the `available` list is re-checked unfiltered before anything is created, so an
        // unavailable or duplicated same-named device fails loudly instead of gaining a twin.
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

    /// The UDID of `platform`'s canonical simulator when it exists, never creating, booting or otherwise
    /// touching it: for a command that only reads what the device left behind. Nil for macOS and for a
    /// device not created yet.
    static func existingUDID(for platform: Platform, environment: [String: String]) async throws -> String? {
        guard platform != .macOS else {
            return nil
        }
        let target = try SimulatorList.target(for: platform, environment: environment)
        return try await listDevices(target, filter: ["available"]).first { $0.name == target.device }?.udid
    }

    /// The pinned-runtime section of `simctl list devices [filter…]`, parsed.
    private static func listDevices(_ target: SimulatorTarget, filter: [String]) async throws -> [SimulatorDevice] {
        let output = try await Shell.run("xcrun", ["simctl", "list", "devices"] + filter, echo: false, stream: false)
        return SimulatorList.devices(heading: target.heading, osVersion: target.osVersion, inListOutput: output)
    }

    /// The `-destination` to build/test `platform` on, plus the simulator UDID behind it (nil for
    /// macOS). Ensures the device exists first; ``BuildDestination`` says why simulators are addressed
    /// by UDID. Announces the destination once, beside the device name, so a log states which device
    /// the run used.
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
        let runtimeIDs = SimulatorList.runtimeIdentifiers(heading: target.heading,
                                                          osVersion: target.osVersion,
                                                          inRuntimesOutput: runtimes)
        guard !runtimeIDs.isEmpty else {
            throw ValidationError("""
            no \(target.heading) \(target.osVersion) simulator runtime installed \
            (\(target.runtimeVariable) in mise.toml [env]) — install it in Xcode ▸ Settings ▸ Components
            """)
        }

        // A runtime built for one device family refuses other models, so each install of the pinned
        // version is tried in turn; the last refusal is the one reported.
        var refusal: (any Error)?
        for runtimeID in runtimeIDs {
            do {
                let create = ["simctl", "create", target.device, deviceTypeID, runtimeID]
                let created = try await Shell.run("xcrun", create, echo: false, stream: false)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                ArmadorLog.output.info("""
                ✓ sim created: \(target.device) — \(target.deviceType) on \(target.heading) \(target.osVersion) \
                (\(runtimeID), \(created))
                """)
                return created
            } catch {
                refusal = error
            }
        }
        throw refusal ?? ValidationError("no runtime accepted \(target.deviceType)")
    }
}
