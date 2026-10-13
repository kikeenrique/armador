//
//  ReferenceImageCorpus.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The committed snapshot references, filed by platform from the file name alone. The platform is
//  the TRAILING slug, matched case-sensitively, because `visionOS` also occurs inside case names:
//  `-ios.png` / `.ios.png`, `-macos.png`, `-visionos.png` (component canvases, lowercase) and
//  `-visionOS.png` / `.visionOS.png` / `…-main.png` (window canvases). A name with none of them is
//  an iOS device-canvas reference. Accessibility references (`AccessibilityTests/__Snapshots__`) are
//  iOS-only by their target and are counted apart.
//

/// The reference images of every module, filed by platform.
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
        /// An accessibility reference (iOS).
        case accessibility
    }

    /// Per module, the number of references in each slot.
    public let counts: [String: [Slot: Int]]

    /// File `paths` — `Projects/<Module>/(SnapshotTests|AccessibilityTests)/__Snapshots__/…/<name>.png`;
    /// any other path is ignored.
    public init(paths: [String]) {
        var counts: [String: [Slot: Int]] = [:]
        for path in paths where path.hasSuffix(".png") {
            let parts = path.split(separator: "/")
            guard parts.count > 4, parts[0] == "Projects", parts[3] == "__Snapshots__" else {
                continue
            }
            let slot: Slot
            switch parts[2] {
            case "AccessibilityTests":
                slot = .accessibility
            case "SnapshotTests":
                slot = Self.slot(ofName: String(parts[parts.count - 1]))
            default:
                continue
            }
            counts[String(parts[1]), default: [:]][slot, default: 0] += 1
        }
        self.counts = counts
    }

    /// The slot of a snapshot reference's file name.
    public static func slot(ofName name: String) -> Slot {
        let stem = String(name.dropLast(".png".count))
        let slugs: [(suffix: String, slot: Slot)] = [
            ("ios", .iOSComponent), ("macos", .macOS), ("visionos", .visionOSComponent),
            ("visionOS", .visionOSWindow), ("visionOS-main", .visionOSWindow)
        ]
        for slug in slugs where stem.hasSuffix("-" + slug.suffix) || stem.hasSuffix("." + slug.suffix) {
            return slug.slot
        }
        return .iOSDevice
    }
}
