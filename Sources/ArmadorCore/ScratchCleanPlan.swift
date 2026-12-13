//
//  ScratchCleanPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The entries one `clean-scratch` run deletes and spares, decided whole before anything is deleted.
///
/// Every guard refuses rather than guesses: a root that is not an absolute, `..`-free path holding a
/// `.git` entry, a `build/` or `tmp/` that is itself a symbolic link (emptying it would empty what it
/// points at), and an entry that is not a bare name. An entry that is a link is removed as the link.
/// `specs/build-and-commands.md` § Style, docs, housekeeping.
public struct ScratchCleanPlan: Equatable, Sendable {
    /// The build scratch directory, relative to the root.
    public static let buildDirectory = "build"
    /// The agent scratch directory, relative to the root.
    public static let tmpDirectory = "tmp"

    /// The project root, absolute.
    public let root: String
    /// The scope the plan was made for.
    public let scope: ScratchScope
    /// Entries spared by `--keep`, relative to the root (`tmp/draft.md`).
    public let kept: [String]
    /// Entries to delete, relative to the root.
    public let targets: [String]

    /// Plans a run of `options` under `root`, reading the tree through `fileSystem`.
    public init(root: String, options: ScratchCleanOptions, fileSystem: ScratchFileSystem) throws(ScratchCleanError) {
        let root = root.count > 1 && root.hasSuffix("/") ? String(root.dropLast()) : root
        guard !root.isEmpty else {
            throw .refused("the project root is empty")
        }
        guard root.hasPrefix("/"), !root.split(separator: "/").contains("..") else {
            throw .refused("\(root) is not an absolute path without '..'")
        }
        guard fileSystem.hasGitEntry(root) else {
            throw .refused("\(root) is not the project root")
        }
        var kept: [String] = []
        var targets: [String] = []
        for directory in options.scope.directories {
            let absolute = root + "/" + directory
            guard !fileSystem.isSymbolicLink(absolute) else {
                throw .refused("refusing \(absolute): a symbolic link, not the project's own directory")
            }
            for name in fileSystem.entries(absolute).sorted(by: Self.globOrder) {
                guard Self.isBareName(name) else {
                    throw .refused("refusing \(absolute)/\(name)")
                }
                let relative = directory + "/" + name
                if options.keep.contains(name) {
                    kept.append(relative)
                } else {
                    targets.append(relative)
                }
            }
        }
        self.root = root
        scope = options.scope
        self.kept = kept
        self.targets = targets
    }

    /// A single path component that names an entry: not empty, no `/`, not `.` or `..`.
    public static func isBareName(_ name: String) -> Bool {
        !name.isEmpty && !name.contains("/") && name != "." && name != ".."
    }

    /// zsh's glob order — letters compared case-folded, then the bytes as written — so entries print
    /// as a shell listing would.
    static func globOrder(_ lhs: String, _ rhs: String) -> Bool {
        let folded = (lhs.lowercased(), rhs.lowercased())
        if folded.0 != folded.1 {
            return folded.0.utf8.lexicographicallyPrecedes(folded.1.utf8)
        }
        return lhs.utf8.lexicographicallyPrecedes(rhs.utf8)
    }

    /// The absolute path of an entry relative to the root.
    public func absolute(_ relative: String) -> String {
        root + "/" + relative
    }

    /// Runs the plan: `emit` gets each status line, in order, and `remove` each
    /// target's absolute path (never called on a dry run). A `remove` error stops the run.
    public func execute(dryRun: Bool, remove: (String) throws -> Void, emit: (String) -> Void) rethrows {
        for entry in kept {
            emit("kept: \(entry)")
        }
        guard !targets.isEmpty else {
            emit("clean-scratch: nothing to delete (\(scope.rawValue))")
            return
        }
        for target in targets {
            if dryRun {
                emit("would delete: \(target)")
            } else {
                try remove(absolute(target))
                emit("deleted: \(target)")
            }
        }
        emit(dryRun ? "clean-scratch: dry run, nothing deleted" :
            "clean-scratch: done (\(scope.rawValue), \(targets.count) entries)")
    }
}
