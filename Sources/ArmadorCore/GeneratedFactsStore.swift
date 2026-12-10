//
//  GeneratedFactsStore.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// `build/armador.json`, the facts `armador generate` gathers. Plain `FileManager` and `Data`, so it
/// builds on Linux.
public struct GeneratedFactsStore: Sendable {
    /// The file's path, repository-relative.
    public static let relativePath = "build/armador.json"

    /// The repository root the inputs hang from.
    public let root: URL
    /// The file itself: `build/armador.json` under ``root`` unless another path is given.
    public let file: URL

    public init(root: URL, file: URL? = nil) {
        self.root = root
        self.file = file ?? root.appendingPathComponent(Self.relativePath)
    }

    /// Replaces the file atomically, so a reader never sees half a document.
    public func write(_ facts: GatheredFacts) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try ArmadorJSON.data(facts).write(to: file, options: .atomic)
    }

    /// The facts, when the file exists, decodes, was gathered by `armadorVersion` and its inputs under
    /// ``root`` still hash to its stamp; else the error saying which.
    public func load(armadorVersion: String = ArmadorCore.armadorVersion,
                     fileManager: FileManager = .default) throws(GeneratedFactsError) -> GatheredFacts {
        let shown = file.path.hasPrefix(root.path + "/") ? Self.relativePath : file.path
        guard let data = fileManager.contents(atPath: file.path) else {
            throw .missing(path: shown)
        }
        let facts: GatheredFacts
        do {
            facts = try ArmadorJSON.decoder().decode(GatheredFacts.self, from: data)
        } catch {
            throw .unreadable(path: shown, reason: "it is not a document this armador writes")
        }
        guard facts.armadorVersion == armadorVersion else {
            throw .otherVersion(path: shown, gathered: facts.armadorVersion, running: armadorVersion)
        }
        guard Self.isCurrent(facts, root: root, fileManager: fileManager) else {
            throw .stale(path: shown)
        }
        return facts
    }

    /// Whether the inputs `facts` was gathered from still hash to its stamp under `root`. A helper file
    /// added or removed since changes the input list, so it counts too.
    public static func isCurrent(_ facts: GatheredFacts, root: URL, fileManager: FileManager = .default) -> Bool {
        let paths = GeneratedFactsStamp.inputPaths(root: root,
                                                   tuistDirectory: facts.tuistDirectory,
                                                   projectDirectories: facts.projects.map(\.path),
                                                   taskFiles: facts.taskFiles,
                                                   fileManager: fileManager)
        return facts.stamp.matches(GeneratedFactsStamp.contents(of: paths, root: root))
    }
}
