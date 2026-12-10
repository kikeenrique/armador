//
//  GatheredScheme.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A scheme a manifest declares, as `build/armador.json` records it.
public struct GatheredScheme: Codable, Equatable, Sendable {
    public let name: String
    /// The targets of the build action, in order.
    public let buildTargets: [String]
    /// The targets of the test action, in order.
    public let testTargets: [String]
    /// The test plans, repository-relative.
    public let testPlans: [String]
    /// Whether the scheme has an archive action.
    public let archives: Bool

    public init(name: String,
                buildTargets: [String] = [],
                testTargets: [String] = [],
                testPlans: [String] = [],
                archives: Bool = false) {
        self.name = name
        self.buildTargets = buildTargets
        self.testTargets = testTargets
        self.testPlans = testPlans
        self.archives = archives
    }

    /// The scheme of `dump`, declared by the manifest in `manifestDirectory` (repository-relative).
    public init(_ dump: TuistSchemeDump, manifestDirectory: String, tuistRootDirectory: String) {
        self.init(name: dump.name,
                  buildTargets: dump.buildTargets,
                  testTargets: dump.testTargets,
                  testPlans: dump.testPlans.compactMap {
                      $0.repositoryRelative(manifestDirectory: manifestDirectory, tuistRootDirectory: tuistRootDirectory)
                  },
                  archives: dump.archives)
    }
}
