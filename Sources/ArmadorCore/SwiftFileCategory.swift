//
//  SwiftFileCategory.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The three buckets the `armador measures` line split reports, read from the repo's layout because
/// sitrep knows no targets.
///
/// A total partition: every path lands in a bucket, so the three file counts add up to
/// `git ls-files '*.swift' | wc -l`.
public enum SwiftFileCategory: String, Codable, Sendable, CaseIterable {
    /// Code that ships inside the app: `<modules folder>/<Module>/Sources/**` (`Projects` by default).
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
    ///
    /// The manifests are wherever `manifests` locates them (``TuistManifestPaths/isManifest(_:)``), so an
    /// app whose `Workspace.swift` and `Project.swift` sit one folder down still counts them as tooling.
    ///
    /// In a Swift package (`package`), a file in a test target's folder is tests, one in any other
    /// target's folder production, and everything else (`Package.swift` among it) tooling.
    public static func classify(path: String,
                                modulesDirectory: String = ModulesLocation.directory,
                                manifests: TuistManifestPaths = .rootLayout,
                                package: GatheredPackage? = nil) -> SwiftFileCategory {
        if let package {
            guard let target = package.target(containing: path) else {
                return .tooling
            }
            return target.isTest ? .tests : .production
        }
        let components = path.split(separator: "/").map(String.init)
        let inModules = ModulesLocation.moduleRelativeComponents(parts: components, modulesDirectory: modulesDirectory)

        if let inModules, inModules.first == "tools" {
            return .tooling
        }
        if manifests.isManifest(path) {
            return .tooling
        }
        if components.first == "Tuist" || components.first == "scripts" {
            return .tooling
        }
        if components.count == 1, components[0] == "Project.swift" || components[0] == "Tuist.swift" {
            return .tooling
        }
        // `<modules folder>/<Module>/<kind>/…` — the component after the module names the kind.
        if let inModules, inModules.count >= 2 {
            if inModules[1] == "Sources" {
                return .production
            }
            if testDirectories.contains(inModules[1]) {
                return .tests
            }
        }
        // The fallback keeps the partition total.
        return .tooling
    }
}
