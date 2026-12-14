//
//  GatheredFacts+Gather.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

extension GatheredFacts {
    /// The facts of a Tuist app from what `tuist` read (``GatheredTuistInputs``: the decoded dumps and
    /// the generated schemes), the mise tasks and the stamp. Pure: all of them are read by the caller.
    public static func gather(armadorVersion: String,
                              tuist: GatheredTuistInputs,
                              tasks: [String],
                              taskFiles: [String],
                              stamp: GeneratedFactsStamp) -> GatheredFacts {
        let tuistDirectory = tuist.tuistDirectory
        let workspace = tuist.workspace
        let projects = tuist.projects
        let projectSchemes = tuist.projectSchemes
        let gathered = projects.map {
            GatheredProject($0.dump,
                            path: $0.path,
                            tuistRootDirectory: tuistDirectory,
                            schemes: projectSchemes[$0.path] ?? [])
        }
        let first = projects.first?.dump
        let templateFile = first?.fileHeaderTemplateFile.flatMap {
            $0.repositoryRelative(manifestDirectory: projects.first?.path ?? tuistDirectory,
                                  tuistRootDirectory: tuistDirectory)
        }
        return GatheredFacts(armadorVersion: armadorVersion,
                             stamp: stamp,
                             tuistDirectory: tuistDirectory,
                             workspaceName: workspace?.name,
                             workspaceSchemes: tuist.workspaceSchemes,
                             projects: gathered,
                             organizationName: gathered.lazy.compactMap(\.organizationName).first,
                             fileHeaderTemplate: first?.fileHeaderTemplate,
                             fileHeaderTemplateFile: templateFile,
                             compatibleXcodeVersions: tuist.config?.compatibleXcodeVersions,
                             defaultScheme: workspaceContainerName(workspace: workspace, firstProject: first),
                             tasks: Array(Set(tasks)).sorted(),
                             taskFiles: taskFiles)
    }

    /// The name of the `.xcworkspace` Tuist generates in the Tuist folder, which is also the default
    /// scheme: the workspace's name, else the first project's; empty with neither.
    public static func workspaceContainerName(workspace: TuistWorkspaceDump?, firstProject: TuistProjectDump?) -> String {
        workspace?.name ?? firstProject?.name ?? ""
    }

    /// The folders of a workspace's projects, repository-relative, from the paths `Workspace.swift`
    /// lists (relative to `tuistDirectory`); a path with a wildcard is left for the caller to expand.
    public static func projectDirectories(_ workspace: TuistWorkspaceDump, tuistDirectory: String) -> [String] {
        workspace.projects.compactMap {
            $0.repositoryRelative(manifestDirectory: tuistDirectory, tuistRootDirectory: tuistDirectory)
        }
    }

    /// `files` (absolute paths) that lie under `root`, made repository-relative, sorted; a file outside
    /// the repository (a global task, a script under the home folder) is dropped, so no machine path
    /// enters the generated file.
    public static func repositoryRelative(_ files: [String], root: String) -> [String] {
        let base = root.hasSuffix("/") ? root : root + "/"
        return Array(Set(files.compactMap { file in
            file.hasPrefix(base) ? String(file.dropFirst(base.count)) : nil
        }))
        .sorted()
    }
}
