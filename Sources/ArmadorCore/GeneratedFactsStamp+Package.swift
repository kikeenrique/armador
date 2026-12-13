//
//  GeneratedFactsStamp+Package.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension GeneratedFactsStamp {
    /// The inputs of a Swift package's facts: `Package.swift` and `Package.resolved`, which decide the
    /// targets and so sit on the side that makes the file stale, like a Tuist app's manifests and
    /// packages; then `mise.toml` and the task files, the side that is only noted. Repository-relative,
    /// only those that exist, sorted, each once.
    public static func packageInputPaths(root: URL,
                                         taskFiles: [String],
                                         fileManager: FileManager = .default) -> [String] {
        Array(Set([GatheredPackage.manifest, "Package.resolved", "mise.toml"] + taskFiles))
            .filter { fileManager.fileExists(atPath: root.appendingPathComponent($0).path) }
            .sorted()
    }

    /// The inputs of `facts` under `root`, for its kind: ``packageInputPaths(root:taskFiles:fileManager:)``
    /// for a Swift package, else ``inputPaths(root:tuistDirectory:projectDirectories:taskFiles:fileManager:)``.
    public static func inputPaths(of facts: GatheredFacts,
                                  root: URL,
                                  fileManager: FileManager = .default) -> [String] {
        switch facts.projectKind {
        case .swiftPackage:
            packageInputPaths(root: root, taskFiles: facts.taskFiles, fileManager: fileManager)
        case .tuistApp:
            inputPaths(root: root,
                       tuistDirectory: facts.tuistDirectory,
                       projectDirectories: facts.projects.map(\.path),
                       taskFiles: facts.taskFiles,
                       fileManager: fileManager)
        }
    }
}
