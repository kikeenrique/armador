//
//  SourcePathCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Whether the paths a lint or format file reads and leaves out reach all of the app's own code.
///
/// The app's own code is every Swift file git does not ignore in a source folder: the ones the
/// gathered facts record for each target, and `Sources` and `Tests` of a package nested at the
/// repository's first level, which the facts do not hold. Tuist's `Derived`, `.build` and `tmp` are left
/// out at any depth, as the header step leaves them out.
public struct SourcePathCheck: Sendable {
    /// The `git` arguments that list the Swift files, tracked or new, that git does not ignore.
    public static let gitArguments = ["ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*.swift"]

    static let generatedFolders: Set<Substring> = [".build", "Derived", "tmp"]

    /// The app's own files by source folder, each file under the first folder that holds it.
    let filesByFolder: [(folder: String, files: [String])]

    /// Sorts `swiftFiles`, repository-relative, into `sourceFolders`.
    public init(sourceFolders: [String], swiftFiles: [String]) {
        var remaining = swiftFiles.filter { Self.generatedFolders.isDisjoint(with: $0.split(separator: "/")) }
        filesByFolder = Set(sourceFolders).sorted().map { folder in
            let prefix = folder.isEmpty || folder == "." ? "" : folder + "/"
            let files = remaining.filter { $0.hasPrefix(prefix) }
            remaining.removeAll { $0.hasPrefix(prefix) }
            return (folder, files)
        }
    }

    /// The source folders of `facts` and of the packages nested in the repository.
    public static func sourceFolders(facts: GatheredFacts, nestedPackages: [String]) -> [String] {
        facts.projects.flatMap(\.targets).flatMap(\.sourceFolders)
            + (facts.package?.targets.map(\.path) ?? [])
            + nestedPackages.flatMap { ["\($0)/Sources", "\($0)/Tests"] }
    }

    /// Judges the paths of the file `configName`, which sits in `folder`: `included` (empty: everything)
    /// and `excluded`, whose keys in that file are `includedKey` and `excludedKey`. The allowed line says
    /// what the file reads and leaves out; it is absent when any path is refused.
    public func report(configName: String,
                       folder: String = "",
                       included: [String],
                       excluded: [String],
                       includedKey: String = "included",
                       excludedKey: String = "excluded") -> SharedSettingsReport {
        guard !included.isEmpty || !excluded.isEmpty else {
            return SharedSettingsReport()
        }
        var report = SharedSettingsReport()
        let reads = included.isEmpty ? "every folder" : included.joined(separator: ", ")
        let leavesOut = excluded.isEmpty ? "nothing" : excluded.joined(separator: ", ")
        report.allowed.append("\(configName) reads: \(reads); leaves out: \(leavesOut)")

        var patterns: [SourcePathPattern] = []
        for (key, entries) in [(includedKey, included), (excludedKey, excluded)] {
            for entry in entries {
                guard let pattern = SourcePathPattern(entry, relativeTo: folder) else {
                    report.refused.append("\(configName): \(key) '\(entry)' cannot be compared with the app's sources; " +
                        "the shared file has no such entry — write a path inside the repository, with `*` or `**` at most")
                    continue
                }
                if key == excludedKey {
                    report.refused += exclusionErrors(pattern, configName: configName, key: key)
                } else {
                    patterns.append(pattern)
                }
            }
        }
        if !included.isEmpty {
            for (folder, files) in filesByFolder {
                let missed = files.filter { file in !patterns.contains { $0.covers(file) } }
                if let first = missed.first {
                    report.refused.append("\(configName): \(includedKey) misses \(missed.count) of the app's own Swift " +
                        "file(s) in \(folder), \(first) among them; the shared file reads every folder — add \(folder)")
                }
            }
        }
        if !report.refused.isEmpty {
            report.allowed = []
        }
        return report
    }

    private func exclusionErrors(_ pattern: SourcePathPattern, configName: String, key: String) -> [String] {
        filesByFolder.compactMap { folder, files in
            let lost = files.filter(pattern.covers)
            return lost.first.map { first in
                "\(configName): \(key) '\(pattern.entry)' leaves out \(lost.count) of the app's own Swift file(s) in " +
                    "\(folder), \(first) among them; the shared file leaves out nothing — remove the entry"
            }
        }
    }
}
