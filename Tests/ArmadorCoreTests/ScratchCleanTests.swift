//
//  ScratchCleanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `clean-scratch`: its arguments, its plan against a described tree, and real deletion in a fixture.
/// The real-fixture suite and the shared helpers are in the extension below, which keeps each body
/// within SwiftLint's length limit.
enum ScratchCleanTests {
    @Suite("clean-scratch arguments")
    struct Options {
        @Test("no argument is the default scope: tmp/, not a dry run, nothing kept")
        func defaults() throws {
            // Given/When: no arguments.
            let options = try ScratchCleanOptions.parse([])

            // Then: the default scope, reported as `default`, empties tmp/ only.
            #expect(options == ScratchCleanOptions())
            #expect(options.scope.rawValue == "default")
            #expect(options.scope.directories == ["tmp"])
        }

        @Test("the last scope flag wins, --dry-run combines with any, and --keep takes both spellings")
        func flags() throws {
            // Given/When: two scope flags, a dry run and three kept names.
            let options = try ScratchCleanOptions.parse([
                "--build",
                "--keep",
                "a.md",
                "--all",
                "--dry-run",
                "--keep=b",
                "--keep",
                "c"
            ])

            // Then: --all wins, and every kept name is recorded in order.
            #expect(options == ScratchCleanOptions(scope: .all, dryRun: true, keep: ["a.md", "b", "c"]))
            #expect(options.scope.directories == ["build", "tmp"])
        }

        @Test("--keep takes the next argument whatever it is, as the shell task did")
        func keepTakesNextArgument() throws {
            // Given/When: --keep followed by what looks like a flag.
            let options = try ScratchCleanOptions.parse(["--keep", "--dry-run"])

            // Then: it is a kept name, not a dry run.
            #expect(options.keep == ["--dry-run"])
            #expect(options.dryRun == false)
        }

        @Test("--root takes a path in both spellings")
        func root() throws {
            // Given/When: each spelling.
            let spaced = try ScratchCleanOptions.parse(["--root", "tmp/fixture"])
            let joined = try ScratchCleanOptions.parse(["--root=tmp/fixture"])

            // Then: both record the path.
            #expect(spaced.root == "tmp/fixture")
            #expect(joined.root == "tmp/fixture")
        }

        @Test("a usage error is one clean-scratch line and exit 2",
              arguments: [
                  (["--bogus"], "clean-scratch: unknown argument '--bogus' (use --build, --tmp, --all, --dry-run, --keep NAME)"),
                  (["tmp"], "clean-scratch: unknown argument 'tmp' (use --build, --tmp, --all, --dry-run, --keep NAME)"),
                  (["--keep"], "clean-scratch: --keep needs a name"),
                  (["--root"], "clean-scratch: --root needs a path"),
                  (["--keep", "a/b"], "clean-scratch: --keep takes a bare entry name"),
                  (["--keep", ".."], "clean-scratch: --keep takes a bare entry name"),
                  (["--keep", ""], "clean-scratch: --keep takes a bare entry name"),
                  (["--keep=../x"], "clean-scratch: --keep takes a bare entry name"),
                  (["--keep="], "clean-scratch: --keep takes a bare entry name")
              ])
        func usageErrors(arguments: [String], message: String) {
            // Given/When: arguments the task does not accept.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanOptions.parse(arguments)
            }

            // Then: the usage message and exit code 2.
            #expect(error?.message == message)
            #expect(error?.exitCode == 2)
        }
    }

    @Suite("clean-scratch plan")
    struct Plan {
        @Test("--all lists build/ then tmp/, each in zsh's case-folded glob order, dot-entries included")
        func order() throws {
            // Given: both scratch directories, listed in no order, mixing case and punctuation.
            let tree = describedTree(listing: [
                "/repo/build": [
                    "TestResults.xcresult",
                    "xcodebuild.log",
                    "docc-check",
                    ".DS_Store",
                    "TestResults-Logic.xcresult",
                    "TestResults-logic-full.xcresult",
                    "TestResults-LogicFull.xcresult",
                    "macos-test-products"
                ],
                "/repo/tmp": ["b.md", "A.md"]
            ])

            // When: an --all run is planned.
            let plan = try ScratchCleanPlan(root: "/repo", options: ScratchCleanOptions(scope: .all), fileSystem: tree)

            // Then: zsh's glob order — build first, case folded, then bytes.
            #expect(plan.targets == [
                "build/.DS_Store", "build/docc-check", "build/macos-test-products", "build/TestResults-logic-full.xcresult",
                "build/TestResults-Logic.xcresult", "build/TestResults-LogicFull.xcresult", "build/TestResults.xcresult",
                "build/xcodebuild.log", "tmp/A.md", "tmp/b.md"
            ])
            #expect(plan.kept.isEmpty)
        }

        @Test("each scope touches only its own directory", arguments: ScratchScope.allCases)
        func scopes(scope: ScratchScope) throws {
            // Given: one entry in each scratch directory and the root's own entries beside them.
            let tree = describedTree(listing: ["/repo/build": ["b"], "/repo/tmp": ["t"], "/repo": ["Projects", "build", "tmp"]])

            // When: the scope is planned.
            let plan = try ScratchCleanPlan(root: "/repo", options: ScratchCleanOptions(scope: scope), fileSystem: tree)

            // Then: only that scope's directories' entries are targets — never the root's own entries.
            #expect(plan.targets == scope.directories.map { $0 == "build" ? "build/b" : "tmp/t" })
        }

        @Test("--keep spares an entry by its name in either directory, and the kept lines come first")
        func keep() throws {
            // Given: a name present in both directories and one present in tmp/ only.
            let tree = describedTree(listing: ["/repo/build": ["draft.md", "log"], "/repo/tmp": ["draft.md", "shot.png", "x"]])
            let options = ScratchCleanOptions(scope: .all, dryRun: true, keep: ["draft.md", "shot.png"])

            // When: the run is planned and dry-run.
            let plan = try ScratchCleanPlan(root: "/repo", options: options, fileSystem: tree)
            let run = execute(plan, dryRun: true)

            // Then: every match is spared and printed first; nothing is removed.
            #expect(plan.kept == ["build/draft.md", "tmp/draft.md", "tmp/shot.png"])
            #expect(plan.targets == ["build/log", "tmp/x"])
            #expect(run.lines == [
                "kept: build/draft.md", "kept: tmp/draft.md", "kept: tmp/shot.png",
                "would delete: build/log", "would delete: tmp/x",
                "clean-scratch: dry run, nothing deleted"
            ])
            #expect(run.removed.isEmpty)
        }

        @Test("a real run removes each target by its absolute path and closes with the scope and count")
        func realRun() throws {
            // Given: two entries in tmp/, the default scope, and a root written with a trailing slash.
            let tree = describedTree(listing: ["/repo/tmp": ["a", "b"]])
            let plan = try ScratchCleanPlan(root: "/repo/", options: ScratchCleanOptions(), fileSystem: tree)

            // When: the plan is executed for real.
            let run = execute(plan, dryRun: false)

            // Then: both go, the trailing slash dropped, and the closing line names `default`.
            #expect(run.removed == ["/repo/tmp/a", "/repo/tmp/b"])
            #expect(run.lines == ["deleted: tmp/a", "deleted: tmp/b", "clean-scratch: done (default, 2 entries)"])
        }

        @Test("nothing to delete says so with the scope, after any kept line, and removes nothing")
        func nothingToDelete() throws {
            // Given: tmp/ holding only a kept entry, build/ missing altogether.
            let tree = describedTree(listing: ["/repo/tmp": ["keep.md"]])
            let plan = try ScratchCleanPlan(
                root: "/repo",
                options: ScratchCleanOptions(scope: .all, keep: ["keep.md"]),
                fileSystem: tree
            )

            // When: the run is executed.
            let run = execute(plan, dryRun: false)

            // Then: the kept line, then the empty-run line.
            #expect(run.lines == ["kept: tmp/keep.md", "clean-scratch: nothing to delete (all)"])
            #expect(run.removed.isEmpty)
        }

        @Test("a root that is not the project's is refused with exit 3 before anything is listed",
              arguments: [
                  ("", "clean-scratch: the project root is empty"),
                  ("repo", "clean-scratch: repo is not an absolute path without '..'"),
                  ("/repo/sub/..", "clean-scratch: /repo/sub/.. is not an absolute path without '..'"),
                  ("/elsewhere", "clean-scratch: /elsewhere is not the project root"),
                  ("/", "clean-scratch: / is not the project root")
              ])
        func refusedRoot(root: String, message: String) {
            // Given: a tree whose only project root is /repo, with scratch entries everywhere.
            let tree = describedTree(listing: ["/elsewhere/tmp": ["x"], "/tmp": ["x"], "/repo/tmp": ["x"]])

            // When: a run is planned at a bad root.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanPlan(root: root, options: ScratchCleanOptions(scope: .all), fileSystem: tree)
            }

            // Then: it is refused, exit 3.
            #expect(error?.message == message)
            #expect(error?.exitCode == 3)
        }

        @Test("a scratch directory that is a symbolic link is refused, so its target is never emptied")
        func symlinkedScratchDirectory() {
            // Given: tmp/ is a link (to somewhere outside the root) with entries behind it.
            let tree = describedTree(links: ["/repo/tmp"], listing: ["/repo/build": ["b"], "/repo/tmp": ["precious"]])

            // When: a run covering tmp/ is planned.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanPlan(root: "/repo", options: ScratchCleanOptions(scope: .all), fileSystem: tree)
            }

            // Then: the whole run is refused — not even build/ is planned.
            #expect(error == .refused("refusing /repo/tmp: a symbolic link, not the project's own directory"))
            #expect(error?.exitCode == 3)
        }

        @Test("a listed entry that is not a bare name is refused, so no target escapes its directory",
              arguments: ["..", ".", "", "../Projects", "sub/../.."])
        func nonBareEntry(name: String) {
            // Given: a listing that names something other than a direct entry.
            let tree = describedTree(listing: ["/repo/tmp": ["fine", name]])

            // When: the run is planned.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanPlan(root: "/repo", options: ScratchCleanOptions(), fileSystem: tree)
            }

            // Then: refused with exit 3, naming the path.
            #expect(error == .refused("refusing /repo/tmp/\(name)"))
        }
    }
}

extension ScratchCleanTests {
    @Suite("clean-scratch on a real fixture")
    struct Fixture {
        /// A throwaway project root holding `.git`, `build/`, `tmp/`, a source folder, and a directory
        /// OUTSIDE the root that a link in tmp/ points at. Symbolic links in its own path are resolved.
        static func make() throws -> (root: String, outside: String) {
            let manager = FileManager.default
            let base = manager.temporaryDirectory
                .appendingPathComponent("clean-scratch-\(UUID().uuidString)")
                .resolvingSymlinksInPath()
                .path
            let root = base + "/repo"
            let outside = base + "/outside"
            for directory in [root + "/.git", root + "/build/sub", root + "/tmp/folder", root + "/Projects", outside] {
                try manager.createDirectory(atPath: directory, withIntermediateDirectories: true)
            }
            for file in [
                root + "/build/log",
                root + "/build/sub/x",
                root + "/tmp/draft.md",
                root + "/tmp/folder/y",
                root + "/tmp/.hidden",
                root + "/Projects/Keep.swift",
                outside + "/precious"
            ] {
                #expect(manager.createFile(atPath: file, contents: Data("x".utf8)))
            }
            try manager.createSymbolicLink(atPath: root + "/tmp/link", withDestinationPath: outside)
            return (root, outside)
        }

        /// Removes the fixture's base directory.
        static func remove(_ fixture: (root: String, outside: String)) {
            try? FileManager.default.removeItem(atPath: (fixture.root as NSString).deletingLastPathComponent)
        }

        @Test("a real --all run empties build/ and tmp/, spares --keep, removes a link but not its target")
        func realDeletion() throws {
            // Given: the fixture and an --all run keeping draft.md.
            let fixture = try Self.make()
            defer { Self.remove(fixture) }
            let options = ScratchCleanOptions(scope: .all, keep: ["draft.md"])
            let plan = try ScratchCleanPlan(root: fixture.root, options: options, fileSystem: .live)

            // When: it is executed with the real file manager.
            var lines: [String] = []
            try plan.execute(dryRun: false,
                             remove: { try FileManager.default.removeItem(atPath: $0) },
                             emit: { lines.append($0) })

            // Then: both directories stay, holding only the kept entry; the link's target and the
            // root's other files are untouched.
            let manager = FileManager.default
            #expect(try manager.contentsOfDirectory(atPath: fixture.root + "/build").isEmpty)
            #expect(try manager.contentsOfDirectory(atPath: fixture.root + "/tmp") == ["draft.md"])
            #expect(manager.fileExists(atPath: fixture.outside + "/precious"))
            #expect(manager.fileExists(atPath: fixture.root + "/Projects/Keep.swift"))
            #expect(lines.first == "kept: tmp/draft.md")
            #expect(lines.last == "clean-scratch: done (all, 5 entries)")
        }

        @Test("a dry run on the real fixture deletes nothing")
        func dryRun() throws {
            // Given: the fixture and a default-scope plan.
            let fixture = try Self.make()
            defer { Self.remove(fixture) }
            let plan = try ScratchCleanPlan(root: fixture.root, options: ScratchCleanOptions(dryRun: true), fileSystem: .live)

            // When: it is dry-run with the real file manager.
            var lines: [String] = []
            try plan.execute(dryRun: true,
                             remove: { try FileManager.default.removeItem(atPath: $0) },
                             emit: { lines.append($0) })

            // Then: every tmp/ entry is listed and still there.
            #expect(plan.targets == ["tmp/.hidden", "tmp/draft.md", "tmp/folder", "tmp/link"])
            #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.root + "/tmp").count == 4)
            #expect(lines.last == "clean-scratch: dry run, nothing deleted")
        }

        @Test("a real tmp/ that is a symbolic link out of the root is refused, and its target survives")
        func symlinkedTmp() throws {
            // Given: the fixture with tmp/ replaced by a link to the outside directory.
            let fixture = try Self.make()
            defer { Self.remove(fixture) }
            try FileManager.default.removeItem(atPath: fixture.root + "/tmp")
            try FileManager.default.createSymbolicLink(atPath: fixture.root + "/tmp", withDestinationPath: fixture.outside)

            // When: a default run is planned.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanPlan(root: fixture.root, options: ScratchCleanOptions(), fileSystem: .live)
            }

            // Then: refused, and the outside file is still there.
            #expect(error == .refused("refusing \(fixture.root)/tmp: a symbolic link, not the project's own directory"))
            #expect(FileManager.default.fileExists(atPath: fixture.outside + "/precious"))
        }

        @Test("a real directory without .git is not a project root")
        func noGit() throws {
            // Given: the fixture without its .git directory.
            let fixture = try Self.make()
            defer { Self.remove(fixture) }
            try FileManager.default.removeItem(atPath: fixture.root + "/.git")

            // When: a default run is planned.
            let error = #expect(throws: ScratchCleanError.self) {
                try ScratchCleanPlan(root: fixture.root, options: ScratchCleanOptions(), fileSystem: .live)
            }

            // Then: refused, and tmp/ keeps its entries.
            #expect(error == .refused("\(fixture.root) is not the project root"))
            #expect(try FileManager.default.contentsOfDirectory(atPath: fixture.root + "/tmp").count == 4)
        }
    }

    /// A described tree for the plan: which directories hold `.git`, which paths are symbolic links,
    /// and what each directory lists. Nothing touches the disk.
    static func describedTree(gitRoots: Set<String> = ["/repo"],
                              links: Set<String> = [],
                              listing: [String: [String]] = [:]) -> ScratchFileSystem {
        ScratchFileSystem(hasGitEntry: { gitRoots.contains($0) },
                          isSymbolicLink: { links.contains($0) },
                          entries: { listing[$0] ?? [] })
    }

    /// The lines a run emits, and the absolute paths it removed.
    static func execute(_ plan: ScratchCleanPlan, dryRun: Bool) -> (lines: [String], removed: [String]) {
        var lines: [String] = []
        var removed: [String] = []
        plan.execute(dryRun: dryRun, remove: { removed.append($0) }, emit: { lines.append($0) })
        return (lines, removed)
    }
}
