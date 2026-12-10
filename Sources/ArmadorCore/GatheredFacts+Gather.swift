//
//  GatheredFacts+Gather.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

extension GatheredFacts {
    /// The facts of decoded dumps: `workspace` when there is a `Workspace.swift`, `config` when there
    /// is a `Tuist.swift`, and each project with its folder (repository-relative), in the workspace's
    /// order. Pure: the dumps, the task list and the stamp are read by the caller.
    public static func gather(armadorVersion: String,
                              tuistDirectory: String,
                              workspace: TuistWorkspaceDump?,
                              config: TuistConfigDump?,
                              projects: [(path: String, dump: TuistProjectDump)],
                              tasks: [String],
                              taskFiles: [String],
                              stamp: GeneratedFactsStamp) -> GatheredFacts {
        let gathered = projects.map { GatheredProject($0.dump, path: $0.path, tuistRootDirectory: tuistDirectory) }
        let first = projects.first?.dump
        let workspaceSchemes = workspace?.schemes.map {
            GatheredScheme($0, manifestDirectory: tuistDirectory, tuistRootDirectory: tuistDirectory)
        } ?? []
        let templateFile = first?.fileHeaderTemplateFile.flatMap {
            $0.repositoryRelative(manifestDirectory: projects.first?.path ?? tuistDirectory,
                                  tuistRootDirectory: tuistDirectory)
        }
        return GatheredFacts(armadorVersion: armadorVersion,
                             stamp: stamp,
                             tuistDirectory: tuistDirectory,
                             workspaceName: workspace?.name,
                             workspaceSchemes: workspaceSchemes,
                             projects: gathered,
                             organizationName: gathered.lazy.compactMap(\.organizationName).first,
                             fileHeaderTemplate: first?.fileHeaderTemplate,
                             fileHeaderTemplateFile: templateFile,
                             compatibleXcodeVersions: config?.compatibleXcodeVersions,
                             defaultScheme: workspace?.name ?? first?.name ?? "",
                             tasks: Array(Set(tasks)).sorted(),
                             taskFiles: taskFiles)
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
