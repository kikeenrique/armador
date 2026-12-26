//
//  ReferenceImageCorpus.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The reference images of every module, filed by platform from the file name alone.
///
/// The platform is the trailing slug, matched case-sensitively, because `visionOS` also occurs inside
/// case names. A name with no slug is an iOS device-canvas reference; accessibility references are
/// iOS-only by their target and counted apart.
public struct ReferenceImageCorpus: Equatable, Sendable {
    /// How a reference file is filed.
    public enum Slot: CaseIterable, Sendable {
        /// `-ios` — an iOS component canvas.
        case iOSComponent
        /// No platform slug — an iOS device canvas.
        case iOSDevice
        /// `-macos`.
        case macOS
        /// `-visionos` — a visionOS component canvas.
        case visionOSComponent
        /// `-visionOS` / `-visionOS-main` — a visionOS window canvas.
        case visionOSWindow
        /// `-tvos`.
        case tvOS
        /// An accessibility reference (iOS).
        case accessibility
    }

    /// Per module, the number of references in each slot.
    public let counts: [String: [Slot: Int]]

    /// File `paths` — `<modulesDirectory>/<Module>/(SnapshotTests|AccessibilityTests)/__Snapshots__/…/<name>.png`;
    /// any other path is ignored.
    public init(paths: [String], modulesDirectory: String = ModulesLocation.directory) {
        var counts: [String: [Slot: Int]] = [:]
        for path in paths where path.hasSuffix(".png") {
            guard let parts = ModulesLocation.moduleRelativeComponents(path, modulesDirectory: modulesDirectory),
                  parts.count > 3, parts[2] == "__Snapshots__" else {
                continue
            }
            let slot: Slot
            switch parts[1] {
            case "AccessibilityTests":
                slot = .accessibility
            case "SnapshotTests":
                slot = Self.slot(ofName: parts[parts.count - 1])
            default:
                continue
            }
            counts[parts[0], default: [:]][slot, default: 0] += 1
        }
        self.counts = counts
    }

    /// The slot of a snapshot reference's file name.
    public static func slot(ofName name: String) -> Slot {
        let stem = String(name.dropLast(".png".count))
        let slugs: [(suffix: String, slot: Slot)] = [
            ("ios", .iOSComponent), ("macos", .macOS), ("visionos", .visionOSComponent),
            ("visionOS", .visionOSWindow), ("visionOS-main", .visionOSWindow), ("tvos", .tvOS)
        ]
        for slug in slugs where stem.hasSuffix("-" + slug.suffix) || stem.hasSuffix("." + slug.suffix) {
            return slug.slot
        }
        return .iOSDevice
    }
}
