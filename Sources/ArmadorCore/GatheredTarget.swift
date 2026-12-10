//
//  GatheredTarget.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// A target of the app's Tuist projects as `build/armador.json` records it.
public struct GatheredTarget: Codable, Equatable, Sendable {
    public let name: String
    /// Tuist's product name (`app`, `framework`, `unit_tests`, `ui_tests`, …).
    public let product: String
    public let bundleId: String?
    /// Tuist's destination names, as the manifest lists them.
    public let destinations: [String]
    /// The armador platforms the destinations map to (``Platform`` raw values), in ``Platform`` order.
    public let platforms: [String]
    /// The destinations armador does not build for yet, kept by name.
    public let unsupportedDestinations: [String]
    /// The minimum OS per platform, keyed as Tuist prints it (`iOS`, `macOS`, …).
    public let deploymentTargets: [String: String]
    /// The folders holding the target's sources, repository-relative; empty when the dump gives none.
    public let sourceFolders: [String]
    /// The targets of the same project this one depends on.
    public let dependencies: [String]

    public init(name: String,
                product: String,
                bundleId: String? = nil,
                destinations: [String] = [],
                deploymentTargets: [String: String] = [:],
                sourceFolders: [String] = [],
                dependencies: [String] = []) {
        self.name = name
        self.product = product
        self.bundleId = bundleId
        self.destinations = destinations
        platforms = TuistDestination.platforms(of: destinations).map(\.rawValue)
        unsupportedDestinations = TuistDestination.unsupported(destinations)
        self.deploymentTargets = deploymentTargets
        self.sourceFolders = sourceFolders
        self.dependencies = dependencies
    }

    /// The target of `dump`, read from the manifest in `manifestDirectory` (repository-relative).
    public init(_ dump: TuistTargetDump, manifestDirectory: String, tuistRootDirectory: String) {
        self.init(name: dump.name,
                  product: dump.product,
                  bundleId: dump.bundleId,
                  destinations: dump.destinations,
                  deploymentTargets: dump.deploymentTargets,
                  sourceFolders: dump.sourceFolders(manifestDirectory: manifestDirectory,
                                                    tuistRootDirectory: tuistRootDirectory),
                  dependencies: dump.targetDependencies)
    }

    /// The kind of test this target runs, nil for a target that is no test bundle: `ui_tests` is
    /// ``TestKind/ui``; `unit_tests` is snapshot or accessibility by ``TestKind/of(target:)``'s name
    /// suffix, else ``TestKind/unit``.
    public var testKind: TestKind? {
        switch product {
        case "ui_tests":
            return .ui
        case "unit_tests":
            if let kind = TestKind.of(target: name)?.kind, kind == .snapshot || kind == .accessibility {
                return kind
            }
            return .unit
        default:
            return nil
        }
    }

    /// Whether the target is an app (the product a scheme launches and archives).
    public var isApp: Bool {
        product == "app"
    }
}
