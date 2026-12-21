//
//  GeneratedFactsStamp.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// What `build/armador.json` was gathered from: the repository-relative input files and one SHA-256
/// over each of their two sides. The Tuist side (manifests, helpers, packages) decides the schemes and
/// targets, so a difference there makes the file stale; the mise side (`mise.toml`, the task files)
/// only adds the task names, so a difference there is a note (``GeneratedFactsFreshness``). A side
/// that gained or lost an input hashes differently too.
public struct GeneratedFactsStamp: Codable, Equatable, Sendable {
    /// The input files, repository-relative, sorted.
    public let inputs: [String]
    /// The inputs on the mise side, a subset of ``inputs``, sorted.
    public let miseInputs: [String]
    /// The SHA-256 over every Tuist-side input's path and contents.
    public let tuistDigest: String
    /// The SHA-256 over every mise-side input's path and contents.
    public let miseDigest: String

    public init(inputs: [String], miseInputs: [String], tuistDigest: String, miseDigest: String) {
        self.inputs = inputs
        self.miseInputs = miseInputs
        self.tuistDigest = tuistDigest
        self.miseDigest = miseDigest
    }

    /// The stamp of `contents` (repository-relative path → bytes; a missing file is absent), each path in
    /// `miseSide` hashed on the mise side and every other one on the Tuist side. On the mise side only
    /// what can change the gathered task names is hashed (``factBearing(path:bytes:)``).
    public init(contents: [String: Data], miseSide: Set<String>) {
        let paths = contents.keys.sorted()
        let mise = paths.filter { miseSide.contains($0) }
        let tuist = paths.filter { !miseSide.contains($0) }
        var miseContents: [String: Data] = [:]
        for path in mise {
            miseContents[path] = Self.factBearing(path: path, bytes: contents[path] ?? Data())
        }
        self.init(inputs: paths,
                  miseInputs: mise,
                  tuistDigest: Self.digest(of: tuist, in: contents),
                  miseDigest: Self.digest(of: mise, in: miseContents))
    }

    /// What of a mise-side file the facts can depend on. A TOML file (`mise.toml`, an included task
    /// file) names the tasks it defines, so all of it counts; a task script's task is named by the
    /// script's path, and `mise tasks ls --hidden` lists it whatever its headers say, so none of its
    /// text counts and only its presence does, through its path.
    static func factBearing(path: String, bytes: Data) -> Data {
        path.hasSuffix(".toml") ? bytes : Data()
    }

    /// The paths hashed on the mise side: `mise.toml` and the files that define the tasks.
    public static func miseSide(taskFiles: [String]) -> Set<String> {
        Set(taskFiles + ["mise.toml"])
    }

    /// The SHA-256 over `paths` (sorted) and their bytes in `contents`.
    static func digest(of paths: [String], in contents: [String: Data]) -> String {
        var data = Data()
        for path in paths {
            // Path, NUL, length, NUL, bytes: no two different trees can join into the same stream.
            let bytes = contents[path] ?? Data()
            data.append(Data("\(path)\u{0}\(bytes.count)\u{0}".utf8))
            data.append(bytes)
        }
        return Checksum.sha256(of: data)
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
            paths += [
                tuist + "/Package.swift",
                tuist + "/Package.resolved",
                tuist + "/Tuist.swift",
                tuist + "/Config.swift",
                beside + "Tuist.swift"
            ]
            let helpers = tuist + "/ProjectDescriptionHelpers"
            if let enumerator = fileManager.enumerator(atPath: root.appendingPathComponent(helpers).path) {
                for case let relative as String in enumerator where relative.hasSuffix(".swift") {
                    paths.append(helpers + "/" + relative)
                }
            }
            if let data = fileManager.contents(atPath: root.appendingPathComponent(tuist + "/Package.swift").path) {
                // swiftlint:disable:next optional_data_string_conversion - lossy on purpose: a stray invalid byte must not hide the literal paths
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

    /// How `current` (the stamp of the inputs read now) compares with this stamp: a Tuist-side
    /// difference is ``GeneratedFactsFreshness/stale`` whatever the mise side says.
    public func freshness(against current: GeneratedFactsStamp) -> GeneratedFactsFreshness {
        if tuistDigest != current.tuistDigest {
            return .stale
        }
        return miseDigest == current.miseDigest ? .current : .miseChanged
    }
}
