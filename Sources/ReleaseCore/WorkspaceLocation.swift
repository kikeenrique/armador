//
//  WorkspaceLocation.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where the generated workspace sits in the app's repository: the folder holding the Tuist manifests,
/// relative to the repository root, as the gathered facts record it (``AppContext/tuistDirectory``);
/// empty for the root itself.
///
/// Every `-workspace` argument and every `tuist` command that needs the Tuist project's folder goes
/// through this type, so an app that keeps its Tuist project in a subfolder (`Apps/`) needs nothing more.
public enum WorkspaceLocation {
    /// The workspace folder in this process, relative to the repository root; empty for the root.
    public static var directory: String {
        AppContextStore.current.tuistDirectory
    }

    /// The generated workspace, relative to the repository root: `<app>.xcworkspace` inside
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
