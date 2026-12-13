//
//  SupportFilesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorSupport
import Foundation
import Testing
@testable import ArmadorCore

@Suite("Support files — the bundle, the writer and the check")
struct SupportFilesTests {
    /// A scratch folder that holds a support folder and an app root, removed by the caller.
    private static func makeScratch() throws -> URL {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("support-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        return scratch
    }

    /// A support folder with a way of working and two shims, the second sorting before the first.
    private static func makeSupport(in scratch: URL) throws -> URL {
        let support = scratch.appendingPathComponent("support")
        try FileManager.default.createDirectory(at: support.appendingPathComponent("tasks"), withIntermediateDirectories: true)
        try "# Way of working\n".write(to: support.appendingPathComponent("wow.md"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\narmador tag\n".write(
            to: support.appendingPathComponent("tasks/release-tag"),
            atomically: true,
            encoding: .utf8
        )
        try "#!/bin/sh\narmador machine\n".write(
            to: support.appendingPathComponent("tasks/machine"),
            atomically: true,
            encoding: .utf8
        )
        return support
    }

    // MARK: - The bundle

    @Test("a missing bundle is an error that names every folder armador looked for")
    func missingBundleNamesTheFolders() throws {
        // Given: a folder with a binary's worth of nothing beside it.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }

        // When: the support files are looked up there.
        let error = #expect(throws: SupportBundleError.self) {
            try SupportBundleLocator.resourceDirectory(bundleName: "Tool_Support", executableDirectory: scratch)
        }

        // Then: the message says they are missing and lists both bundle names it expected.
        let message = try #require(error?.description)
        #expect(message.contains("support files are missing"))
        #expect(message.contains(scratch.appendingPathComponent("Tool_Support.bundle").path))
        #expect(message.contains(scratch.appendingPathComponent("Tool_Support.resources").path))
        #expect(message.contains("mise install"))
    }

    @Test("a bundle is found flat, with Contents/Resources, and under the name other platforms use")
    func bundleShapes() throws {
        // Given: three folders, each with the bundle in one of its shapes.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let shapes = [
            "flat": "Tool_Support.bundle",
            "xcode": "Tool_Support.bundle/Contents/Resources",
            "linux": "Tool_Support.resources"
        ]
        for (folder, resources) in shapes {
            let directory = scratch.appendingPathComponent(folder).appendingPathComponent(resources)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try "x".write(to: directory.appendingPathComponent("wow.md"), atomically: true, encoding: .utf8)
        }

        // When/Then: each lookup answers the folder that holds wow.md.
        for (folder, resources) in shapes {
            let found = try SupportBundleLocator.resourceDirectory(bundleName: "Tool_Support",
                                                                   executableDirectory: scratch.appendingPathComponent(folder))
            #expect(found.standardizedFileURL.path
                == scratch.appendingPathComponent(folder).appendingPathComponent(resources).standardizedFileURL.path)
        }
    }

    @Test("a binary reached through a symlink finds the bundle beside the real file, as Homebrew links bin into libexec")
    func bundleBesideSymlinkTarget() throws {
        // Given: libexec/ holding the binary and its bundle, and bin/ holding only a relative link to it.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let libexec = scratch.appendingPathComponent("libexec")
        let resources = libexec.appendingPathComponent("Tool_Support.bundle")
        try FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        try "x".write(to: resources.appendingPathComponent("wow.md"), atomically: true, encoding: .utf8)
        try "".write(to: libexec.appendingPathComponent("tool"), atomically: true, encoding: .utf8)
        let link = scratch.appendingPathComponent("bin/tool")
        try FileManager.default.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "../libexec/tool")

        // When: the bundle is looked up from the link.
        let found = try SupportBundleLocator.resourceDirectory(bundleName: "Tool_Support", executable: link)

        // Then: it is the bundle in libexec/.
        #expect(found.resolvingSymlinksInPath().path == resources.resolvingSymlinksInPath().path)
    }

    @Test("a bundle without wow.md is reported as incomplete, not as missing")
    func incompleteBundle() throws {
        // Given: an empty bundle folder.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("Tool_Support.bundle"),
                                                withIntermediateDirectories: true)

        // When/Then: the error names the file that is not there.
        #expect(throws: SupportBundleError.incomplete(directory: scratch.appendingPathComponent("Tool_Support.bundle").path,
                                                      missingFile: "wow.md")) {
            try SupportBundleLocator.resourceDirectory(bundleName: "Tool_Support", executableDirectory: scratch)
        }
    }

    // MARK: - What is written

    @Test("the way of working goes to .armador/wow.md under a generated header; shims go to mise/tasks unchanged")
    func generatedFiles() throws {
        // Given: a support folder.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let support = try Self.makeSupport(in: scratch)

        // When: the files to write are read from it.
        let files = try SupportFiles.generatedFiles(supportDirectory: support)

        // Then: the way of working comes first with its header, then the shims sorted, executable.
        #expect(files.map(\.relativePath)
            == [".armador/wow.md", "mise/tasks/machine", "mise/tasks/release-tag", ".armador/files"])
        #expect(files[3].contents == ".armador/files\n.armador/wow.md\nmise/tasks/machine\nmise/tasks/release-tag\n")
        #expect(files[0].contents.hasPrefix("<!-- Generated by armador"))
        #expect(files[0].contents.hasSuffix("-->\n\n# Way of working\n"))
        #expect(!files[0].isExecutable)
        #expect(files[1] == GeneratedFile(
            relativePath: "mise/tasks/machine",
            contents: "#!/bin/sh\narmador machine\n",
            isExecutable: true
        ))
    }

    @Test("a Swift package receives the way of working and only the shims it can run")
    func packageReceivesItsShims() throws {
        // Given: a support folder with a shim a package can run and one the guard stops there.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let support = try Self.makeSupport(in: scratch)

        // When: the files are read for each kind.
        let app = try SupportFiles.generatedFiles(supportDirectory: support, kind: .tuistApp)
        let package = try SupportFiles.generatedFiles(supportDirectory: support, kind: .swiftPackage)

        // Then: the app gets both shims, the package only `machine`, and each list names what it got.
        #expect(app.map(\.relativePath)
            == [".armador/wow.md", "mise/tasks/machine", "mise/tasks/release-tag", ".armador/files"])
        #expect(package.map(\.relativePath) == [".armador/wow.md", "mise/tasks/machine", ".armador/files"])
        #expect(package[2].contents == ".armador/files\n.armador/wow.md\nmise/tasks/machine\n")
        #expect(package[0] == app[0])
    }

    @Test("an app's task list is every shim; a package's is the shims of packageTasks, sorted")
    func tasksForKind() {
        // Given: shim names in no order.
        let available = ["status", "machine", "archive", "generate"]

        // When/Then: the app keeps them all, the package keeps the two it can run.
        #expect(SupportFiles.tasks(for: .tuistApp, available: available) == ["archive", "generate", "machine", "status"])
        #expect(SupportFiles.tasks(for: .swiftPackage, available: available) == ["generate", "machine"])
    }

    @Test("an app that became a package loses the shims a package cannot run on the next write; its own task stays")
    func appTurnedPackageDropsShims() throws {
        // Given: a root written as an app, with a task of its own.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let support = try Self.makeSupport(in: scratch)
        let root = scratch.appendingPathComponent("app")
        try SupportSync.write(SupportFiles.generatedFiles(supportDirectory: support, kind: .tuistApp), root: root)
        let own = root.appendingPathComponent("mise/tasks/app-only")
        try "#!/bin/sh\n".write(to: own, atomically: true, encoding: .utf8)

        // When: the files are written for a package.
        let package = try SupportFiles.generatedFiles(supportDirectory: support, kind: .swiftPackage)
        let result = try SupportSync.write(package, root: root)

        // Then: the shim the guard would stop is removed through the list, and nothing else.
        #expect(result.removed == ["mise/tasks/release-tag"])
        #expect(result.written == [".armador/files"])
        #expect(FileManager.default.fileExists(atPath: own.path))
        #expect(SupportSync.drift(package, root: root).isEmpty)
    }

    // MARK: - The writer and the check

    @Test("writing fills an empty app, a second write changes nothing, and the check then passes")
    func writeThenCheck() throws {
        // Given: an app root with nothing generated in it.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let files = try SupportFiles.generatedFiles(supportDirectory: Self.makeSupport(in: scratch))
        let root = scratch.appendingPathComponent("app")
        #expect(SupportSync.drift(files, root: root).map(\.kind) == [.missing, .missing, .missing, .missing])

        // When: the files are written, twice.
        let first = try SupportSync.write(files, root: root)
        let second = try SupportSync.write(files, root: root)

        // Then: the first write reports all three, the second none; the shims are executable.
        #expect(first.written == files.map(\.relativePath))
        #expect(first.removed.isEmpty)
        #expect(second.written.isEmpty)
        #expect(second.removed.isEmpty)
        #expect(SupportSync.drift(files, root: root).isEmpty)
        #expect(FileManager.default.isExecutableFile(atPath: root.appendingPathComponent("mise/tasks/machine").path))
        #expect(!FileManager.default.isExecutableFile(atPath: root.appendingPathComponent(".armador/wow.md").path))
    }

    @Test("an edited file, a deleted file and a shim that lost its executable bit are each reported")
    func driftKinds() throws {
        // Given: a written app, then one file edited, one deleted, one made non-executable.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let files = try SupportFiles.generatedFiles(supportDirectory: Self.makeSupport(in: scratch))
        let root = scratch.appendingPathComponent("app")
        try SupportSync.write(files, root: root)
        try "edited\n".write(to: root.appendingPathComponent(".armador/wow.md"), atomically: true, encoding: .utf8)
        try FileManager.default.removeItem(at: root.appendingPathComponent("mise/tasks/machine"))
        try FileManager.default.setAttributes([.posixPermissions: 0o644],
                                              ofItemAtPath: root.appendingPathComponent("mise/tasks/release-tag").path)

        // When: the app is checked.
        let drift = SupportSync.drift(files, root: root)

        // Then: each fault is named, and the report ends with what to do.
        #expect(drift == [
            SupportDrift(relativePath: ".armador/wow.md", kind: .differs),
            SupportDrift(relativePath: "mise/tasks/machine", kind: .missing),
            SupportDrift(relativePath: "mise/tasks/release-tag", kind: .notExecutable)
        ])
        let lines = SupportSync.failureLines(drift)
        #expect(lines.first == "✗ 3 generated file(s) are not what the pinned armador writes:")
        #expect(lines.contains("  • mise/tasks/machine is missing"))
        #expect(lines.last?.contains("mise install") == true)

        // When: the files are written again. Then: only the three are rewritten and the check passes.
        #expect(try SupportSync.write(files, root: root).written.count == 3)
        #expect(SupportSync.drift(files, root: root).isEmpty)
    }

    @Test("a drifted app fails the check with a check failure that exits 1, and a current one passes")
    func requireCurrentIsACheckFailure() throws {
        // Given: a written app with one generated file edited.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let files = try SupportFiles.generatedFiles(supportDirectory: Self.makeSupport(in: scratch))
        let root = scratch.appendingPathComponent("app")
        try SupportSync.write(files, root: root)
        try "edited\n".write(to: root.appendingPathComponent(".armador/wow.md"), atomically: true, encoding: .utf8)

        // When: the app is required to be current.
        let failure = #expect(throws: SupportCheckFailure.self) {
            try SupportSync.requireCurrent(files, root: root)
        }

        // Then: the failure names the file, carries the report lines and exits 1, not the usage code.
        #expect(failure?.drift == [SupportDrift(relativePath: ".armador/wow.md", kind: .differs)])
        #expect(failure?.lines.first == "✗ 1 generated file(s) are not what the pinned armador writes:")
        #expect(failure?.exitCode == 1)

        // When: the files are written again. Then: the requirement holds, and `machine` has a passing line
        // in the form of its other checks.
        try SupportSync.write(files, root: root)
        try SupportSync.requireCurrent(files, root: root)
        #expect(SupportSync.passLine(files) == "✓ generated files: \(files.count) current, as the pinned armador writes them")
    }

    @Test("an app's own task beside the shared ones is left alone")
    func appTasksAreUntouched() throws {
        // Given: an app with a task of its own.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let files = try SupportFiles.generatedFiles(supportDirectory: Self.makeSupport(in: scratch))
        let root = scratch.appendingPathComponent("app")
        let own = root.appendingPathComponent("mise/tasks/app-only")
        try FileManager.default.createDirectory(at: own.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "#!/bin/sh\n".write(to: own, atomically: true, encoding: .utf8)

        // When: the shared files are written and checked.
        try SupportSync.write(files, root: root)

        // Then: the app's task is as it was, and it is no drift.
        #expect(try String(contentsOf: own, encoding: .utf8) == "#!/bin/sh\n")
        #expect(SupportSync.drift(files, root: root).isEmpty)
    }

    @Test("a shim an earlier armador wrote and this one no longer ships is reported, then removed; nothing else is")
    func obsoleteFilesAreRemoved() throws {
        // Given: an app written by an armador with two shims, plus a task of the app's own.
        let scratch = try Self.makeScratch()
        defer { try? FileManager.default.removeItem(at: scratch) }
        let support = try Self.makeSupport(in: scratch)
        let root = scratch.appendingPathComponent("app")
        try SupportSync.write(SupportFiles.generatedFiles(supportDirectory: support), root: root)
        let own = root.appendingPathComponent("mise/tasks/app-only")
        try "#!/bin/sh\n".write(to: own, atomically: true, encoding: .utf8)

        // When: a later armador ships one shim fewer.
        try FileManager.default.removeItem(at: support.appendingPathComponent("tasks/release-tag"))
        let later = try SupportFiles.generatedFiles(supportDirectory: support)

        // Then: the check names the leftover shim and the stale list, and the write removes the shim.
        #expect(SupportSync.drift(later, root: root) == [
            SupportDrift(relativePath: ".armador/files", kind: .differs),
            SupportDrift(relativePath: "mise/tasks/release-tag", kind: .obsolete)
        ])
        let result = try SupportSync.write(later, root: root)
        #expect(result.removed == ["mise/tasks/release-tag"])
        #expect(result.written == [".armador/files"])
        #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent("mise/tasks/release-tag").path))
        #expect(FileManager.default.fileExists(atPath: own.path), "the app's own task is never removed")
        #expect(SupportSync.drift(later, root: root).isEmpty)
    }

    @Test("a list entry that points outside the app is ignored, so nothing out there can be removed")
    func manifestPathsAreConfined() {
        // Given: a list with a normal entry, an absolute path, a climbing path and a blank line.
        let text = "mise/tasks/machine\n/etc/hosts\n../outside\nmise/../../outside\n\n"
        // When/Then: only the entry inside the app survives.
        #expect(SupportFiles.manifestPaths(text) == ["mise/tasks/machine"])
    }

    // MARK: - The shipped bundle

    @Test("the bundle this package builds holds the way of working and a shim per shared task, each calling armador")
    func shippedBundle() throws {
        // Given/When: the files generated from the package's own support bundle.
        let files = try SupportFiles.generatedFiles(supportDirectory: SupportBundle.moduleResourceDirectory)
        let shims = files.dropFirst().filter { $0.relativePath != SupportFiles.manifestPath }

        // Then: the way of working is there, and every shim is a mise file task that runs armador.
        #expect(files.first?.relativePath == SupportFiles.wowPath)
        #expect(files.first?.contents.contains("# Way of working") == true)
        #expect(shims.map(\.relativePath).contains("mise/tasks/machine"))
        #expect(shims.map(\.relativePath).contains("mise/tasks/release-tag"))
        for shim in shims {
            #expect(shim.contents.hasPrefix("#!/usr/bin/env zsh\n#MISE description="), "\(shim.relativePath)")
            #expect(shim.contents.contains("# Generated by armador"), "\(shim.relativePath)")
            #expect(shim.contents.hasSuffix(" \"$@\"\n"), "\(shim.relativePath)")
            #expect(shim.contents.contains("\narmador "), "\(shim.relativePath)")
        }
    }

    @Test("a package receives exactly the shipped shims whose armador command the package guard lets run")
    func packageTasksFollowTheGuard() throws {
        // Given: every shipped shim and the armador command it runs.
        let files = try SupportFiles.generatedFiles(supportDirectory: SupportBundle.moduleResourceDirectory)
        let shims = files.filter { $0.relativePath.hasPrefix(SupportFiles.tasksDirectory + "/") }
        let runnable = try shims.filter { shim in
            let line = try #require(shim.contents.split(separator: "\n").first { $0.hasPrefix("armador ") })
            let command = String(line.split(separator: " ")[1])
            return SwiftPackageGuard.commands.contains(command)
        }

        // When: the shims a package receives are listed.
        let package = try SupportFiles.generatedFiles(supportDirectory: SupportBundle.moduleResourceDirectory,
                                                      kind: .swiftPackage)

        // Then: they are the runnable ones, and the way of working goes to both kinds.
        #expect(Set(runnable.map(\.relativePath)) == Set(SupportFiles.packageTasks.map { "mise/tasks/\($0)" }))
        #expect(package.map(\.relativePath)
            == [SupportFiles.wowPath, "mise/tasks/generate", "mise/tasks/machine", SupportFiles.manifestPath])
    }
}
