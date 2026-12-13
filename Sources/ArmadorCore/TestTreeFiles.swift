//
//  TestTreeFiles.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `check-test-plans` and `test-matrix` both read from the app's tree — the modules and the Tuist
/// helpers — read one way, so the two commands never disagree on which targets exist.
public enum TestTreeFiles {
    /// The folder that makes a folder under the modules folder a module.
    public static let sourcesFolder = "Sources"

    /// The Tuist helpers folder when the manifests and `Tuist/` sit at the repository root; the commands
    /// read the one ``TuistManifestPaths/helpersFolder`` gives.
    public static let helpersFolder = "Tuist/ProjectDescriptionHelpers"

    /// Whether a folder under the modules folder that holds `folders` is a module. Only a folder with
    /// `Sources/` is: a tooling folder or any other folder outside the Tuist graph has no target, so its
    /// tests would be targets no plan can list and tests nothing runs.
    public static func isModule(folders: Set<String>) -> Bool {
        folders.contains(sourcesFolder)
    }

    /// Each folder directly under `directory`, with the names of the folders it holds, hidden ones left
    /// out; `nil` when `directory` is no folder.
    public static func folders(in directory: URL, fileManager: FileManager = .default) throws -> [String: Set<String>]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (no folder) is not empty (an empty folder)
        guard isDirectory(directory, fileManager: fileManager) else {
            return nil
        }
        var folders: [String: Set<String>] = [:]
        for name in try directoryNames(in: directory, fileManager: fileManager) {
            folders[name] = try Set(directoryNames(in: directory.appendingPathComponent(name), fileManager: fileManager))
        }
        return folders
    }

    /// The modules under `directory`: the folders of ``folders(in:fileManager:)`` that ``isModule(folders:)``
    /// accepts; `nil` when `directory` is no folder.
    public static func modules(in directory: URL, fileManager: FileManager = .default) throws -> [String: Set<String>]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (no folder) is not empty (no module)
        try folders(in: directory, fileManager: fileManager)?.filter { isModule(folders: $0.value) }
    }

    /// Every `.swift` file under `folder` of `root`, subfolders included — Tuist compiles the helpers
    /// that way — keyed by its path relative to `root`; none when the folder is missing.
    public static func swiftFiles(under folder: String,
                                  of root: URL,
                                  fileManager: FileManager = .default) throws -> [String: String] {
        let directory = root.appendingPathComponent(folder)
        let paths = fileManager.enumerator(atPath: directory.path)?
            .compactMap { $0 as? String }
            .filter { $0.hasSuffix(".swift") } ?? []
        var files: [String: String] = [:]
        for path in paths {
            files["\(folder)/\(path)"] = try String(contentsOf: directory.appendingPathComponent(path), encoding: .utf8)
        }
        return files
    }

    private static func isDirectory(_ url: URL, fileManager: FileManager) -> Bool {
        var isDirectory: ObjCBool = false
        return fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// The names of the folders directly in `directory`, hidden ones left out.
    private static func directoryNames(in directory: URL, fileManager: FileManager) throws -> [String] {
        try fileManager.contentsOfDirectory(atPath: directory.path).filter { name in
            !name.hasPrefix(".") && isDirectory(directory.appendingPathComponent(name), fileManager: fileManager)
        }
    }
}
