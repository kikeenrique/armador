//
//  GatheredProject.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// One Tuist project (one `Project.swift`) as `build/armador.json` records it.
public struct GatheredProject: Codable, Equatable, Sendable {
    public let name: String
    /// The project's folder, repository-relative; empty for the repository root.
    public let path: String
    public let organizationName: String?
    public let targets: [GatheredTarget]
    /// The schemes the manifest declares; empty when Tuist generates one per target.
    public let schemes: [GatheredScheme]

    public init(name: String,
                path: String,
                organizationName: String? = nil,
                targets: [GatheredTarget] = [],
                schemes: [GatheredScheme] = []) {
        self.name = name
        self.path = path
        self.organizationName = organizationName
        self.targets = targets
        self.schemes = schemes
    }

    /// The project of `dump`, whose `Project.swift` sits in `path`.
    public init(_ dump: TuistProjectDump, path: String, tuistRootDirectory: String) {
        self.init(name: dump.name,
                  path: path,
                  organizationName: dump.organizationName,
                  targets: dump.targets.map {
                      GatheredTarget($0, manifestDirectory: path, tuistRootDirectory: tuistRootDirectory)
                  },
                  schemes: dump.schemes.map {
                      GatheredScheme($0, manifestDirectory: path, tuistRootDirectory: tuistRootDirectory)
                  })
    }
}
