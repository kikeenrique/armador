//
//  GatheredFacts+Scheme.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

extension GatheredFacts {
    /// Every target of every project, in project order.
    public var allTargets: [GatheredTarget] {
        projects.flatMap(\.targets)
    }

    /// The facts of ``defaultScheme``, nil when no scheme of that name exists.
    public var defaultSchemeFacts: SchemeFacts? {
        scheme(named: defaultScheme)
    }

    /// Every scheme name a command can be given: the declared ones (workspace, then each project), then
    /// one per target Tuist generates; sorted, each once.
    public var schemeNames: [String] {
        let declared = workspaceSchemes.map(\.name) + projects.flatMap { $0.schemes.map(\.name) }
        return Array(Set(declared + allTargets.map(\.name))).sorted()
    }

    /// The facts of the scheme named `name`, nil when there is none.
    ///
    /// A declared scheme (the workspace's first, then each project's) builds its build action's
    /// targets and tests its test action's. Otherwise the scheme is the one Tuist generates for the
    /// target of that name: it builds that target, and its tests are the test targets that depend on
    /// it.
    public func scheme(named name: String) -> SchemeFacts? {
        let declared = workspaceSchemes.first { $0.name == name }
            ?? projects.lazy.compactMap { $0.schemes.first { $0.name == name } }.first
        if let declared {
            return facts(name: name, declared: true, build: declared.buildTargets, tests: declared.testTargets,
                         testPlans: declared.testPlans, archives: declared.archives)
        }
        guard allTargets.contains(where: { $0.name == name }) else {
            return nil
        }
        let tests = allTargets.filter { $0.testKind != nil && $0.dependencies.contains(name) }.map(\.name)
        return facts(name: name, declared: false, build: [name], tests: tests, testPlans: [], archives: false)
    }

    private func facts(name: String,
                       declared: Bool,
                       build: [String],
                       tests: [String],
                       testPlans: [String],
                       archives: Bool) -> SchemeFacts {
        let built = build.compactMap(target(named:))
        let destinations = built.flatMap(\.destinations)
        let app = built.first(where: \.isApp)
        var deploymentTargets = app?.deploymentTargets ?? [:]
        for target in built {
            deploymentTargets.merge(target.deploymentTargets) { kept, _ in kept }
        }
        var byKind: [TestKind: [String]] = [:]
        for test in tests {
            if let kind = target(named: test)?.testKind ?? TestKind.of(target: test)?.kind {
                byKind[kind, default: []].append(test)
            }
        }
        return SchemeFacts(name: name,
                           declared: declared,
                           targets: build,
                           platforms: TuistDestination.platforms(of: destinations),
                           unsupportedDestinations: TuistDestination.unsupported(destinations),
                           appTarget: app?.name,
                           bundleIdentifier: app?.bundleId,
                           deploymentTargets: deploymentTargets,
                           testTargets: byKind,
                           testPlans: testPlans,
                           archives: archives)
    }

    /// The target named `name`; the first project's when two projects share the name.
    public func target(named name: String) -> GatheredTarget? {
        allTargets.first { $0.name == name }
    }
}
