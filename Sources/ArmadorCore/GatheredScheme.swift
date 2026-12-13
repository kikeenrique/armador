//
//  GatheredScheme.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A scheme Tuist generated, read from its `.xcscheme` file, as `build/armador.json` records it.
public struct GatheredScheme: Codable, Equatable, Sendable {
    public let name: String
    /// The targets of the build action, in order.
    public let buildTargets: [String]
    /// The build action's targets marked for archiving, in order.
    public let archivedTargets: [String]
    /// The targets of the test action, skipped ones left out, in order.
    public let testTargets: [String]
    /// The test plans, repository-relative.
    public let testPlans: [String]

    public init(name: String,
                buildTargets: [String] = [],
                archivedTargets: [String] = [],
                testTargets: [String] = [],
                testPlans: [String] = []) {
        self.name = name
        self.buildTargets = buildTargets
        self.archivedTargets = archivedTargets
        self.testTargets = testTargets
        self.testPlans = testPlans
    }

    /// The scheme `name` of `file`, whose `.xcodeproj` or `.xcworkspace` sits in `containerDirectory`
    /// (repository-relative); a test plan outside the repository is left out.
    public init(name: String, file: XcodeSchemeFile, containerDirectory: String) {
        self.init(name: name,
                  buildTargets: file.buildTargets,
                  archivedTargets: file.archivedTargets,
                  testTargets: file.testTargets,
                  testPlans: file.testPlans.compactMap {
                      TuistPathDump(pathString: $0, type: "relativeToManifest")
                          .repositoryRelative(manifestDirectory: containerDirectory, tuistRootDirectory: containerDirectory)
                  })
    }
}
