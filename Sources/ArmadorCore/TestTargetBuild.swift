//
//  TestTargetBuild.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// What a test target builds for: its destinations and the lowest system of each platform.
///
/// Two targets are equal when they build alike: the destinations are kept in one order, whatever order
/// Tuist's dump lists them in, and a lowest system only for a platform the target builds for.
struct TestTargetBuild: Hashable {
    /// The destination names, in ``TuistDestination/ordered(_:)``'s order.
    let destinations: [String]
    /// The platforms those destinations build for.
    let platforms: Set<Platform>
    /// The minimum OS version per platform.
    let deploymentTargets: [Platform: String]

    init(destinations: [String], deploymentTargets: [Platform: String]) {
        self.destinations = TuistDestination.ordered(destinations)
        let platforms = Set(TuistDestination.platforms(of: destinations))
        self.platforms = platforms
        self.deploymentTargets = deploymentTargets.filter { platforms.contains($0.key) }
    }

    /// What the gathered facts hold for `target`.
    init(_ target: GatheredTarget) {
        var versions: [Platform: String] = [:]
        for platform in Platform.allCases {
            versions[platform] = target.deploymentTargets[TestMatrixDocument.name(of: platform)]
        }
        self.init(destinations: target.destinations, deploymentTargets: versions)
    }

    /// What the kind's call in the manifests declares for every target of the kind.
    init(_ manifest: TestKindManifest) {
        self.init(destinations: manifest.destinations, deploymentTargets: manifest.deploymentTargets)
    }

    /// Both builds together: two projects may name a target alike.
    func union(_ other: TestTargetBuild) -> TestTargetBuild {
        TestTargetBuild(destinations: destinations + other.destinations,
                        deploymentTargets: deploymentTargets.merging(other.deploymentTargets) { kept, _ in kept })
    }
}
