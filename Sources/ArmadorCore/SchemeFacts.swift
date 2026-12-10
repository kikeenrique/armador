//
//  SchemeFacts.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// What armador needs about one scheme, worked out from ``GatheredFacts`` by
/// ``GatheredFacts/scheme(named:)``.
public struct SchemeFacts: Equatable, Sendable {
    public let name: String
    /// Whether a manifest declares the scheme; false for the one Tuist generates per target.
    public let declared: Bool
    /// The targets the scheme builds.
    public let targets: [String]
    /// The platforms of those targets' destinations, in ``Platform`` order.
    public let platforms: [Platform]
    /// Their destinations armador does not build for yet, sorted.
    public let unsupportedDestinations: [String]
    /// The first app the scheme builds, nil when it builds none.
    public let appTarget: String?
    /// That app's bundle identifier.
    public let bundleIdentifier: String?
    /// The minimum OS per platform: the app's, else the first value any built target gives.
    public let deploymentTargets: [String: String]
    /// The scheme's test targets by kind; a kind with none is absent.
    public let testTargets: [TestKind: [String]]
    /// The scheme's test plans, repository-relative.
    public let testPlans: [String]
    /// Whether the scheme has an archive action.
    public let archives: Bool

    public init(name: String,
                declared: Bool,
                targets: [String],
                platforms: [Platform],
                unsupportedDestinations: [String],
                appTarget: String?,
                bundleIdentifier: String?,
                deploymentTargets: [String: String],
                testTargets: [TestKind: [String]],
                testPlans: [String],
                archives: Bool) {
        self.name = name
        self.declared = declared
        self.targets = targets
        self.platforms = platforms
        self.unsupportedDestinations = unsupportedDestinations
        self.appTarget = appTarget
        self.bundleIdentifier = bundleIdentifier
        self.deploymentTargets = deploymentTargets
        self.testTargets = testTargets
        self.testPlans = testPlans
        self.archives = archives
    }
}
