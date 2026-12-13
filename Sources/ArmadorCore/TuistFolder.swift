//
//  TuistFolder.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where an app keeps its Tuist manifests, found before any fact is gathered: the repository root when
/// it holds a `Workspace.swift` or `Project.swift`, else the one folder one level down that does.
public enum TuistFolder {
    /// The files that mark a folder of Tuist manifests.
    public static let markers = ["Workspace.swift", "Project.swift"]

    /// Folders one level down never searched: scratch, generated output and Tuist's own folder, whose
    /// `ProjectDescriptionHelpers` are no project.
    public static let skipped: Set<String> = ["build", "tmp", "Derived", "Tuist"]

    /// The Tuist folder under `root`, repository-relative (empty for the root itself). A root that holds
    /// a marker wins over its subfolders, so a root project with module projects below stays one match.
    public static func locate(root: URL, fileManager: FileManager = .default) throws(TuistFolderError) -> String {
        func holdsMarker(_ url: URL) -> Bool {
            markers.contains { fileManager.fileExists(atPath: url.appendingPathComponent($0).path) }
        }
        if holdsMarker(root) {
            return ""
        }
        let names = (try? fileManager.contentsOfDirectory(atPath: root.path)) ?? []
        let found = names.sorted().filter { name in
            var isDirectory: ObjCBool = false
            let url = root.appendingPathComponent(name)
            return !name.hasPrefix(".") && !skipped.contains(name)
                && fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
                && holdsMarker(url)
        }
        switch found.count {
        case 0:
            throw .none
        case 1:
            return found[0]
        default:
            throw .several(found)
        }
    }

    /// The `Tuist/` folder serving the manifests in `tuistDirectory` (repository-relative), found as
    /// Tuist finds it: from that folder upward to the repository root, the first `Tuist` directory.
    /// Repository-relative; nil when there is none.
    public static func helpersFolder(root: URL,
                                     tuistDirectory: String,
                                     fileManager: FileManager = .default) -> String? {
        var parts = tuistDirectory.split(separator: "/").map(String.init)
        while true {
            let candidate = (parts + ["Tuist"]).joined(separator: "/")
            var isDirectory: ObjCBool = false
            if fileManager.fileExists(atPath: root.appendingPathComponent(candidate).path, isDirectory: &isDirectory),
               isDirectory.boolValue {
                return candidate
            }
            guard parts.popLast() != nil else {
                return nil
            }
        }
    }
}
