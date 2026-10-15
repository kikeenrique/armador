//
//  ScratchCleanPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  What `armador clean-scratch` would delete, decided before anything is: the entries directly in
//  `build/` and/or `tmp/` under the project root, minus the `--keep` names. The task exists so an
//  agent can reset scratch without `rm -rf`, so every guard refuses (exit 3) rather than guesses:
//
//    · the root must be a non-empty absolute path with no `..` component and hold a `.git` entry —
//      a misresolved root never turns this into a delete of something the repo does not own;
//    · a scratch directory that is itself a symbolic link is refused: emptying it would empty
//      whatever it points at, outside the root;
//    · every listed entry must be a bare name, so a target is always `<root>/<build|tmp>/<name>`.
//
//  An entry that is a symbolic link is a target like any other; the command removes the link, never
//  what it points at. Entries are listed in zsh's glob order (ASCII case folded, then byte order),
//  the order the shell task printed them in.
//

/// The entries one `clean-scratch` run deletes and spares.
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

    /// zsh's glob order: letters compared case-folded, then the bytes as written.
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

    /// Runs the plan: `emit` gets each line the shell task printed, in its order, and `remove` each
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
