//
//  SwiftFileCategory.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which bucket a tracked `.swift` file belongs to: shipped product code, test code, or the tooling
//  that builds and checks both. sitrep can count types but knows nothing about targets, so this is
//  the half of `armador measures` that reads the repo's own layout.
//
//  The rule is a TOTAL partition — every path lands somewhere, and the final `else` is `tooling`
//  rather than a `nil` that would let files vanish between the three columns. That matters because
//  the doc's reader adds the three file counts up and expects `git ls-files '*.swift' | wc -l`.
//

import Foundation

/// The three buckets the `armador measures` line split reports.
public enum SwiftFileCategory: String, Codable, Sendable, CaseIterable {
    /// Code that ships inside the app: `Projects/<Module>/Sources/**`.
    case production
    /// Code that verifies it: every test directory a module owns, plus its Example / host apps.
    case tests
    /// Code that builds, generates or checks the other two: manifests, scripts, `Projects/tools/**`.
    case tooling

    /// The directory names directly under `Projects/<Module>/` that hold test-side code. `Testing/`
    /// is a module's shared mock/fixture target (consumed only by tests), and `Example/` /
    /// `AccessibilityHost/` are harness apps that exist to run suites — none of them ship.
    private static let testDirectories: Set<String> = [
        "Tests",
        "UITests",
        "SnapshotTests",
        "AccessibilityTests",
        "Testing",
        "Example",
        "AccessibilityHost"
    ]

    /// Classify one **repo-relative** path (as `git ls-files` prints it).
    ///
    /// Order matters: `Projects/tools/**` is checked before the module rule, so the tool package's own
    /// `Sources/` and `Tests/` are tooling rather than splitting across production and tests.
    ///
    /// > Important: `Projects/TestsCoreKit/Sources/**` classifies as **production** — by path it is a
    /// > module's `Sources/`, and by target kind it genuinely is a framework the test targets link.
    /// > It is test *infrastructure*, not tests, and this rule deliberately does not special-case it.
    public static func classify(path: String) -> SwiftFileCategory {
        let components = path.split(separator: "/").map(String.init)

        // The tool packages (`Projects/tools/Armador`, …) are tooling whole, Sources and Tests alike.
        if components.count >= 2, components[0] == "Projects", components[1] == "tools" {
            return .tooling
        }
        // Manifests and scripts: the Tuist graph description and the loose `scripts/*.swift`.
        if components.first == "Tuist" || components.first == "scripts" {
            return .tooling
        }
        if components.count == 1, components[0] == "Project.swift" || components[0] == "Tuist.swift" {
            return .tooling
        }
        // `Projects/<Module>/<kind>/…` — the third component names the kind.
        if components.count >= 3, components[0] == "Projects" {
            if components[2] == "Sources" {
                return .production
            }
            if testDirectories.contains(components[2]) {
                return .tests
            }
        }
        // Anything else is tooling by construction, so the three buckets stay a total partition.
        return .tooling
    }
}
