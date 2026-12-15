//
//  GeneratedFactsStore.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// `build/armador.json`, the facts `armador generate` gathers. Plain `FileManager` and `Data`, so it
/// builds on Linux.
public struct GeneratedFactsStore: Sendable {
    /// The one field every armador's document carries, read when the whole document does not decode.
    private struct WriterVersion: Decodable {
        let armadorVersion: String
    }

    /// The file's path, repository-relative.
    public static let relativePath = "build/armador.json"

    /// The note printed when only the mise side changed since the file was gathered.
    public static let miseChangedNote = """
    ⚠︎ mise.toml or a task file changed since \(relativePath) was gathered; run `mise run generate` \
    if a task or a variable changed
    """

    /// The repository root the inputs hang from.
    public let root: URL
    /// The file itself: `build/armador.json` under ``root`` unless another path is given.
    public let file: URL

    public init(root: URL, file: URL? = nil) {
        self.root = root
        self.file = file ?? root.appendingPathComponent(Self.relativePath)
    }

    /// How the inputs `facts` was gathered from compare with its stamp under `root`. A helper file
    /// added or removed since changes the input list, so it counts too.
    public static func freshness(_ facts: GatheredFacts,
                                 root: URL,
                                 fileManager: FileManager = .default) -> GeneratedFactsFreshness {
        let paths = GeneratedFactsStamp.inputPaths(of: facts, root: root, fileManager: fileManager)
        let current = GeneratedFactsStamp(contents: GeneratedFactsStamp.contents(of: paths, root: root),
                                          miseSide: GeneratedFactsStamp.miseSide(taskFiles: facts.taskFiles))
        return facts.stamp.freshness(against: current)
    }

    /// Replaces the file atomically, so a reader never sees half a document.
    public func write(_ facts: GatheredFacts) throws {
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try ArmadorJSON.data(facts).write(to: file, options: .atomic)
    }

    /// The facts, when the file exists, decodes, was gathered by `armadorVersion` and the Tuist side
    /// of its inputs under ``root`` still hashes to its stamp; else the error saying which. A file
    /// written by another armador version is reported as that version's, even when its shape does not
    /// decode; a file with no readable version, or this version's with another shape, as not a document
    /// this armador writes. When only the mise side changed, the facts load and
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
            // Every armador writes its version at the top level, so a document another version's shape
            // keeps from decoding is still told apart from a file armador never wrote.
            if let other = try? ArmadorJSON.decoder().decode(WriterVersion.self, from: data),
               other.armadorVersion != armadorVersion {
                throw .otherVersion(path: shown, gathered: other.armadorVersion, running: armadorVersion)
            }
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
}
