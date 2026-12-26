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
/// iOS-only by their target and counted apart. A name that ends in what looks like a slug and files
/// nowhere is counted as a device canvas too, and named in ``unknownSlugs``.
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

        /// The platform whose references the slot holds.
        public var platform: Platform {
            switch self {
            case .iOSComponent,
                 .iOSDevice,
                 .accessibility:
                .iOS
            case .macOS:
                .macOS
            case .visionOSComponent,
                 .visionOSWindow:
                .visionOS
            case .tvOS:
                .tvOS
            }
        }
    }

    /// Per module, the number of references in each slot.
    public let counts: [String: [Slot: Int]]
    /// Per module, the number of snapshot references under each slug that no platform of the app explains,
    /// as written. ``counts`` holds them among the iOS device canvases.
    public let unknownSlugs: [String: [String: Int]]

    /// File `paths` — `<modulesDirectory>/<Module>/(SnapshotTests|AccessibilityTests)/__Snapshots__/…/<name>.png`;
    /// any other path is ignored. `platforms` are the app's: the slug of another one is unknown. iOS slugs
    /// are always known.
    public init(paths: [String],
                modulesDirectory: String = ModulesLocation.directory,
                platforms: [Platform] = Platform.allCases) {
        var counts: [String: [Slot: Int]] = [:]
        var unknownSlugs: [String: [String: Int]] = [:]
        for path in paths where path.hasSuffix(".png") {
            guard let parts = ModulesLocation.moduleRelativeComponents(path, modulesDirectory: modulesDirectory),
                  parts.count > 3, parts[2] == "__Snapshots__" else {
                continue
            }
            var slot: Slot
            switch parts[1] {
            case "AccessibilityTests":
                slot = .accessibility
            case "SnapshotTests":
                let name = parts[parts.count - 1]
                slot = Self.slot(ofName: name)
                let isForeign = slot.platform != .iOS && !platforms.contains(slot.platform)
                if isForeign || slot == .iOSDevice, let slug = Self.platformLikeSlug(ofName: name) {
                    unknownSlugs[parts[0], default: [:]][slug, default: 0] += 1
                    slot = .iOSDevice
                }
            default:
                continue
            }
            counts[parts[0], default: [:]][slot, default: 0] += 1
        }
        self.counts = counts
        self.unknownSlugs = unknownSlugs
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

    /// The end of a reference's file name when it reads as a platform's slug, as written: a platform's
    /// name in any case, or one letter away from it, with a `-main` after it kept. Nil for any other name,
    /// which is a device canvas's.
    ///
    /// `ios` is matched exactly but for its case: words such as `bios` are one letter away from it.
    public static func platformLikeSlug(ofName name: String) -> String? {
        let stem = name.dropLast(".png".count)
        let main = "-main"
        let base = stem.lowercased().hasSuffix(main) ? stem.dropLast(main.count) : stem
        guard let separator = base.lastIndex(where: { $0 == "-" || $0 == "." }) else {
            return nil
        }
        let start = base.index(after: separator)
        let word = base[start...].lowercased()
        let resembles = Platform.allCases.contains { platform in
            word == platform.rawValue || platform != .iOS && isOneEditApart(word, platform.rawValue)
        }
        return resembles ? String(stem[start...]) : nil
    }

    /// Whether one letter added, dropped or changed, or two neighbours swapped, turns `word` into `other`.
    private static func isOneEditApart(_ word: String, _ other: String) -> Bool {
        var left = Array(word)
        var right = Array(other)
        while let first = left.first, first == right.first {
            left.removeFirst()
            right.removeFirst()
        }
        while let last = left.last, last == right.last {
            left.removeLast()
            right.removeLast()
        }
        return max(left.count, right.count) == 1 || left.count == 2 && left == right.reversed()
    }
}
