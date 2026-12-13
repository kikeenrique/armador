//
//  GatheredFacts+Scheme.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension GatheredFacts {
    /// Every target of every project, in project order.
    public var allTargets: [GatheredTarget] {
        projects.flatMap(\.targets)
    }

    /// Every generated scheme: the workspace's, then each project's, in order.
    public var allSchemes: [GatheredScheme] {
        workspaceSchemes + projects.flatMap(\.schemes)
    }

    /// The facts of ``defaultScheme``, nil when no scheme of that name exists.
    public var defaultSchemeFacts: SchemeFacts? {
        scheme(named: defaultScheme)
    }

    /// Every scheme name a command can be given: the generated schemes', sorted, each once.
    public var schemeNames: [String] {
        Array(Set(allSchemes.map(\.name))).sorted()
    }

    /// The facts of the scheme named `name` (the workspace's first, then each project's), nil when
    /// there is none. Nothing is inferred: Tuist's generated schemes group test targets by name, not by
    /// dependency, so only the scheme file says what a scheme tests.
    public func scheme(named name: String) -> SchemeFacts? {
        guard let scheme = allSchemes.first(where: { $0.name == name }) else {
            return nil
        }
        let built = scheme.buildTargets.compactMap(target(named:))
        let destinations = built.flatMap(\.destinations)
        let app = built.first(where: \.isApp)
        var deploymentTargets = app?.deploymentTargets ?? [:]
        for target in built {
            deploymentTargets.merge(target.deploymentTargets) { kept, _ in kept }
        }
        var byKind: [TestKind: [String]] = [:]
        for test in scheme.testTargets {
            if let kind = target(named: test)?.testKind ?? TestKind.of(target: test)?.kind {
                byKind[kind, default: []].append(test)
            }
        }
        return SchemeFacts(name: name,
                           targets: scheme.buildTargets,
                           platforms: TuistDestination.platforms(of: destinations),
                           unsupportedDestinations: TuistDestination.unsupported(destinations),
                           appTarget: app?.name,
                           bundleIdentifier: app?.bundleId,
                           deploymentTargets: deploymentTargets,
                           testTargets: byKind,
                           testPlans: scheme.testPlans,
                           archives: scheme.archivedTargets.contains { target(named: $0)?.isApp == true })
    }

    /// The target named `name`; the first project's when two projects share the name.
    public func target(named name: String) -> GatheredTarget? {
        allTargets.first { $0.name == name }
    }
}
