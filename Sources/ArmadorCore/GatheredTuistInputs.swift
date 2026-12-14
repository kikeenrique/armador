//
//  GatheredTuistInputs.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What the caller read from a Tuist app for ``GatheredFacts/gather(armadorVersion:tuist:tasks:taskFiles:stamp:)``:
/// the Tuist folder, the decoded dumps and the schemes of the generated workspace and projects. Pure
/// values: reading them (`tuist dump`, the `.xcscheme` files) is the caller's.
public struct GatheredTuistInputs: Sendable {
    /// The folder holding `Workspace.swift` or `Project.swift`, repository-relative; empty for the root.
    public let tuistDirectory: String
    /// The decoded `Workspace.swift`, when there is one.
    public let workspace: TuistWorkspaceDump?
    /// The decoded `Tuist.swift`, when there is one.
    public let config: TuistConfigDump?
    /// Each project with its folder (repository-relative), in the workspace's order.
    public let projects: [(path: String, dump: TuistProjectDump)]
    /// The schemes read from the generated workspace.
    public let workspaceSchemes: [GatheredScheme]
    /// The schemes read from each generated project, keyed by the project's folder.
    public let projectSchemes: [String: [GatheredScheme]]

    public init(tuistDirectory: String,
                workspace: TuistWorkspaceDump?,
                config: TuistConfigDump?,
                projects: [(path: String, dump: TuistProjectDump)],
                workspaceSchemes: [GatheredScheme],
                projectSchemes: [String: [GatheredScheme]]) {
        self.tuistDirectory = tuistDirectory
        self.workspace = workspace
        self.config = config
        self.projects = projects
        self.workspaceSchemes = workspaceSchemes
        self.projectSchemes = projectSchemes
    }
}
