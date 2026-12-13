//
//  TuistWorkspaceDump.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A `Workspace.swift` as `tuist dump workspace --path <dir>` prints it: only the fields armador reads.
/// Its schemes are not among them: the generated `.xcscheme` files are what xcodebuild runs.
public struct TuistWorkspaceDump: Decodable, Equatable, Sendable {
    private enum CodingKeys: String, CodingKey {
        case name, projects
    }

    public let name: String
    /// The projects the workspace lists, as written in the manifest.
    public let projects: [TuistPathDump]

    public init(name: String, projects: [TuistPathDump] = []) {
        self.name = name
        self.projects = projects
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        projects = try container.decodeIfPresent([TuistPathDump].self, forKey: .projects) ?? []
    }
}
