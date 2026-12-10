//
//  GeneratedFactsStamp.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// What `build/armador.json` was gathered from: the repository-relative input files and one SHA-256
/// over their contents. A tree whose inputs hash differently, or that gained or lost an input, no
/// longer matches.
public struct GeneratedFactsStamp: Codable, Equatable, Sendable {
    /// The input files, repository-relative, sorted.
    public let inputs: [String]
    /// The SHA-256 over every input's path and contents.
    public let digest: String

    public init(inputs: [String], digest: String) {
        self.inputs = inputs
        self.digest = digest
    }

    /// The stamp of `contents` (repository-relative path → bytes; a missing file is absent).
    public init(contents: [String: Data]) {
        let paths = contents.keys.sorted()
        var data = Data()
        for path in paths {
            // Path, NUL, length, NUL, bytes: no two different trees can join into the same stream.
            let bytes = contents[path] ?? Data()
            data.append(Data("\(path)\u{0}\(bytes.count)\u{0}".utf8))
            data.append(bytes)
        }
        self.init(inputs: paths, digest: Checksum.sha256(of: data))
    }

    /// Whether `current` (the inputs' contents read now) is what this stamp was made from.
    public func matches(_ current: [String: Data]) -> Bool {
        self == GeneratedFactsStamp(contents: current)
    }

    /// The manifest inputs under the Tuist folder `tuistDirectory` (repository-relative, empty for the
    /// root): `Tuist.swift`, `Workspace.swift`, each project's `Project.swift`, every `.swift` under
    /// `Tuist/ProjectDescriptionHelpers`; then `mise.toml` and the task files. Repository-relative,
    /// only those that exist, sorted, each once.
    public static func inputPaths(root: URL,
                                  tuistDirectory: String,
                                  projectDirectories: [String],
                                  taskFiles: [String],
                                  fileManager: FileManager = .default) -> [String] {
        let prefix = tuistDirectory.isEmpty ? "" : tuistDirectory + "/"
        var paths = [prefix + "Tuist.swift", prefix + "Workspace.swift", "mise.toml"]
        paths += projectDirectories.map { $0.isEmpty ? "Project.swift" : $0 + "/Project.swift" }
        paths += taskFiles
        let helpers = prefix + "Tuist/ProjectDescriptionHelpers"
        if let enumerator = fileManager.enumerator(atPath: root.appendingPathComponent(helpers).path) {
            for case let relative as String in enumerator where relative.hasSuffix(".swift") {
                paths.append(helpers + "/" + relative)
            }
        }
        return Array(Set(paths))
            .filter { fileManager.fileExists(atPath: root.appendingPathComponent($0).path) }
            .sorted()
    }

    /// The contents of `paths` under `root`; a file that cannot be read is left out.
    public static func contents(of paths: [String], root: URL) -> [String: Data] {
        var contents: [String: Data] = [:]
        for path in paths {
            contents[path] = try? Data(contentsOf: root.appendingPathComponent(path))
        }
        return contents
    }
}
