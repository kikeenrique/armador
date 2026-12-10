//
//  TuistWorkspaceDump.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A `Workspace.swift` as `tuist dump workspace --path <dir>` prints it: only the fields armador reads.
public struct TuistWorkspaceDump: Decodable, Equatable, Sendable {
    public let name: String
    /// The projects the workspace lists, as written in the manifest.
    public let projects: [TuistPathDump]
    /// The schemes the workspace itself declares.
    public let schemes: [TuistSchemeDump]

    public init(name: String, projects: [TuistPathDump] = [], schemes: [TuistSchemeDump] = []) {
        self.name = name
        self.projects = projects
        self.schemes = schemes
    }

    private enum CodingKeys: String, CodingKey {
        case name, projects, schemes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decode(String.self, forKey: .name)
        projects = try container.decodeIfPresent([TuistPathDump].self, forKey: .projects) ?? []
        schemes = try container.decodeIfPresent([TuistSchemeDump].self, forKey: .schemes) ?? []
    }
}
