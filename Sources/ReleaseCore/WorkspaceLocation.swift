//
//  WorkspaceLocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Where the generated workspace sits in the app's repository: the folder `WORKSPACE_DIR` names,
/// relative to the repository root, else the root itself.
///
/// Every `-workspace` argument and every `tuist` command that needs the Tuist project's folder goes
/// through this type, so an app that keeps its Tuist project in a subfolder (`Apps/`) sets one variable.
public enum WorkspaceLocation {
    /// The variable that names the folder holding the generated workspace.
    public static let directoryVariable = "WORKSPACE_DIR"

    /// The workspace folder in this process, relative to the repository root; empty for the root.
    public static let directory = directory(environment: ProcessInfo.processInfo.environment)

    /// The workspace folder `WORKSPACE_DIR` names in `environment`, normalised (no empty or `.`
    /// component, no leading or trailing `/`); empty when unset, blank or `.`, which means the root.
    public static func directory(environment: [String: String]) -> String {
        let value = environment[directoryVariable]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return value
            .split(separator: "/", omittingEmptySubsequences: true)
            .filter { $0 != "." }
            .joined(separator: "/")
    }

    /// The generated workspace, relative to the repository root: `<APP_NAME>.xcworkspace` inside
    /// `directory`.
    public static func workspacePath(directory: String = directory,
                                     workspaceName: String = AppIdentity.workspaceName) -> String {
        directory.isEmpty ? workspaceName : directory + "/" + workspaceName
    }

    /// The generated workspace under `root`.
    public static func workspace(in root: URL,
                                 directory: String = directory,
                                 workspaceName: String = AppIdentity.workspaceName) -> URL {
        root.appendingPathComponent(workspacePath(directory: directory, workspaceName: workspaceName))
    }

    /// The folder holding the generated workspace under `root` — the Tuist project's folder.
    public static func directoryURL(in root: URL, directory: String = directory) -> URL {
        directory.isEmpty ? root : root.appendingPathComponent(directory)
    }

    /// The `--path` options a `tuist` command run from the repository root needs to find the Tuist
    /// project: none at the root, so today's command lines stay unchanged.
    public static func tuistPathArguments(directory: String = directory) -> [String] {
        directory.isEmpty ? [] : ["--path", directory]
    }
}
