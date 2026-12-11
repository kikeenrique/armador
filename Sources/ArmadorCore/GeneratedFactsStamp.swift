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

    /// The manifest inputs of the Tuist folder `tuistDirectory` (repository-relative, empty for the
    /// root): `Tuist.swift`, `Config.swift`, `Workspace.swift`, each project's `Project.swift`; from the
    /// `Tuist/` folder ``TuistFolder/helpersFolder(root:tuistDirectory:fileManager:)`` finds (which may sit
    /// above the manifests), every `.swift` under `ProjectDescriptionHelpers`, `Package.swift`,
    /// `Package.resolved`, `Tuist.swift` and `Config.swift` there and beside it, and the `Package.swift`
    /// of each local package `Tuist/Package.swift` names by a literal path; then `mise.toml` and the task
    /// files. Repository-relative, only those that exist, sorted, each once. The generated `.xcscheme`
    /// files are no input: they are untracked output of `tuist generate`.
    public static func inputPaths(root: URL,
                                  tuistDirectory: String,
                                  projectDirectories: [String],
                                  taskFiles: [String],
                                  fileManager: FileManager = .default) -> [String] {
        let prefix = tuistDirectory.isEmpty ? "" : tuistDirectory + "/"
        var paths = [prefix + "Tuist.swift", prefix + "Config.swift", prefix + "Workspace.swift", "mise.toml"]
        paths += projectDirectories.map { $0.isEmpty ? "Project.swift" : $0 + "/Project.swift" }
        paths += taskFiles
        if let tuist = TuistFolder.helpersFolder(root: root, tuistDirectory: tuistDirectory, fileManager: fileManager) {
            let beside = tuist.split(separator: "/").dropLast().map { $0 + "/" }.joined()
            paths += [tuist + "/Package.swift", tuist + "/Package.resolved", tuist + "/Tuist.swift",
                      tuist + "/Config.swift", beside + "Tuist.swift"]
            let helpers = tuist + "/ProjectDescriptionHelpers"
            if let enumerator = fileManager.enumerator(atPath: root.appendingPathComponent(helpers).path) {
                for case let relative as String in enumerator where relative.hasSuffix(".swift") {
                    paths.append(helpers + "/" + relative)
                }
            }
            if let data = fileManager.contents(atPath: root.appendingPathComponent(tuist + "/Package.swift").path) {
                paths += localPackagePaths(packageManifest: String(decoding: data, as: UTF8.self)).compactMap {
                    TuistPathDump(pathString: $0 + "/Package.swift", type: "relativeToManifest")
                        .repositoryRelative(manifestDirectory: tuist, tuistRootDirectory: tuist)
                }
            }
        }
        return Array(Set(paths))
            .filter { fileManager.fileExists(atPath: root.appendingPathComponent($0).path) }
            .sorted()
    }

    /// The paths of the `.package(path: "…")` dependencies of a `Package.swift`, as written. Only a plain
    /// string literal right after `path:` is read; an interpolated or computed path, or the older
    /// `.package(name:path:)` form, is not, as reading it would need the manifest evaluated.
    public static func localPackagePaths(packageManifest text: String) -> [String] {
        let blank: (Character) -> Bool = { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\r" }
        var paths: [String] = []
        var rest = Substring(text)
        while let start = rest.range(of: ".package(") {
            rest = rest[start.upperBound...]
            let argument = rest.drop(while: blank)
            guard argument.hasPrefix("path:") else {
                continue
            }
            let value = argument.dropFirst("path:".count).drop(while: blank)
            guard value.first == "\"" else {
                continue
            }
            let body = value.dropFirst()
            guard let close = body.firstIndex(of: "\"") else {
                continue
            }
            let path = String(body[..<close])
            if !path.isEmpty, !path.contains("\\(") {
                paths.append(path)
            }
        }
        return paths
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
