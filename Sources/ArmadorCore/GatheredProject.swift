//
//  GatheredProject.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One Tuist project (one `Project.swift`) as `build/armador.json` records it.
public struct GatheredProject: Codable, Equatable, Sendable {
    public let name: String
    /// The project's folder, repository-relative; empty for the repository root.
    public let path: String
    public let organizationName: String?
    public let targets: [GatheredTarget]
    /// The schemes Tuist generated under the project's `.xcodeproj`, read from their files.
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

    /// The project of `dump`, whose `Project.swift` sits in `path`, with the schemes generated for it.
    public init(_ dump: TuistProjectDump, path: String, tuistRootDirectory: String, schemes: [GatheredScheme]) {
        self.init(name: dump.name,
                  path: path,
                  organizationName: dump.organizationName,
                  targets: dump.targets.map {
                      GatheredTarget($0, manifestDirectory: path, tuistRootDirectory: tuistRootDirectory)
                  },
                  schemes: schemes)
    }
}
