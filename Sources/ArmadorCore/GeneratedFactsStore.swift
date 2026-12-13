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

    /// The note printed when only the mise side changed since the file was gathered.
    public static let miseChangedNote = """
    ⚠︎ mise.toml or a task file changed since \(relativePath) was gathered; run `mise run generate` \
    if a task or a variable changed
    """

    /// The facts, when the file exists, decodes, was gathered by `armadorVersion` and the Tuist side
    /// of its inputs under ``root`` still hashes to its stamp; else the error saying which. A file
    /// written by an armador whose stamp had one combined hash does not decode, and is reported as not
    /// a document this armador writes. When only the mise side changed, the facts load and
    /// `onMiseChange` is called with ``miseChangedNote``.
    public func load(armadorVersion: String = ArmadorCore.armadorVersion,
                     fileManager: FileManager = .default,
                     onMiseChange: (String) -> Void = { _ in }) throws(GeneratedFactsError) -> GatheredFacts {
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
        switch Self.freshness(facts, root: root, fileManager: fileManager) {
        case .current:
            break
        case .miseChanged:
            onMiseChange(Self.miseChangedNote)
        case .stale:
            throw .stale(path: shown)
        }
        return facts
    }

    /// How the inputs `facts` was gathered from compare with its stamp under `root`. A helper file
    /// added or removed since changes the input list, so it counts too.
    public static func freshness(_ facts: GatheredFacts,
                                 root: URL,
                                 fileManager: FileManager = .default) -> GeneratedFactsFreshness {
        let paths = GeneratedFactsStamp.inputPaths(root: root,
                                                   tuistDirectory: facts.tuistDirectory,
                                                   projectDirectories: facts.projects.map(\.path),
                                                   taskFiles: facts.taskFiles,
                                                   fileManager: fileManager)
        let current = GeneratedFactsStamp(contents: GeneratedFactsStamp.contents(of: paths, root: root),
                                          miseSide: GeneratedFactsStamp.miseSide(taskFiles: facts.taskFiles))
        return facts.stamp.freshness(against: current)
    }
}
