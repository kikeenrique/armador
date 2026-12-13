//
//  SupportSync.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Writes the generated files into an app, and tells whether the app's copies are current.
public enum SupportSync {
    /// What to tell someone whose generated files drifted.
    public static let remedy = """
    These files are generated: run `mise install` (its postinstall hook runs `armador support-write`, \
    which writes, updates and removes them) and commit the result. After a pin bump, the bump and this diff belong in one commit.
    """

    /// Brings `root` to what `files` says: writes every file that is missing or differs, creating
    /// folders as needed, and removes every file an earlier armador listed and this one no longer
    /// ships. Returns the paths written and the paths removed.
    @discardableResult
    public static func write(_ files: [GeneratedFile],
                             root: URL,
                             fileManager: FileManager = .default) throws -> (written: [String], removed: [String]) {
        let removed = obsolete(files, root: root, fileManager: fileManager)
        for path in removed {
            try fileManager.removeItem(at: root.appendingPathComponent(path))
        }
        var written: [String] = []
        for file in files where drift(of: file, root: root, fileManager: fileManager) != nil {
            let url = root.appendingPathComponent(file.relativePath)
            try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.contents.utf8).write(to: url, options: .atomic)
            let permissions = file.isExecutable ? 0o755 : 0o644
            try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
            written.append(file.relativePath)
        }
        return (written, removed)
    }

    /// Every file under `root` that is missing, differs or lost its executable bit, then every file
    /// that is no longer shipped.
    public static func drift(_ files: [GeneratedFile], root: URL, fileManager: FileManager = .default) -> [SupportDrift] {
        files.compactMap { drift(of: $0, root: root, fileManager: fileManager) }
            + obsolete(files, root: root, fileManager: fileManager).map { SupportDrift(relativePath: $0, kind: .obsolete) }
    }

    /// The files the app's own list names that `files` no longer contains and that still exist. Only
    /// a file an earlier armador listed is ever a candidate; an app's own task never is.
    private static func obsolete(_ files: [GeneratedFile], root: URL, fileManager: FileManager) -> [String] {
        let manifest = root.appendingPathComponent(SupportFiles.manifestPath)
        guard let data = fileManager.contents(atPath: manifest.path),
              let text = String(data: data, encoding: .utf8) else {
            return []
        }
        let current = Set(files.map(\.relativePath))
        return SupportFiles.manifestPaths(text)
            .filter { !current.contains($0) && fileManager.fileExists(atPath: root.appendingPathComponent($0).path) }
            .sorted()
    }

    /// Throws a ``SupportCheckFailure`` naming every drifted file, or returns when `root` is current.
    public static func requireCurrent(_ files: [GeneratedFile],
                                      root: URL,
                                      fileManager: FileManager = .default) throws(SupportCheckFailure) {
        let drifted = drift(files, root: root, fileManager: fileManager)
        guard drifted.isEmpty else {
            throw SupportCheckFailure(drift: drifted)
        }
    }

    /// The line of a passed check, in the `✓ <check>: <detail>` form of `armador machine`'s other checks.
    public static func passLine(_ files: [GeneratedFile]) -> String {
        "✓ generated files: \(files.count) current, as the pinned armador writes them"
    }

    /// The lines of a failed check: one per drifted file, then the remedy.
    public static func failureLines(_ drift: [SupportDrift]) -> [String] {
        ["✗ \(drift.count) generated file(s) are not what the pinned armador writes:"]
            + drift.map { "  • \($0.line)" }
            + [remedy]
    }

    private static func drift(of file: GeneratedFile, root: URL, fileManager: FileManager) -> SupportDrift? {
        let url = root.appendingPathComponent(file.relativePath)
        guard let data = fileManager.contents(atPath: url.path) else {
            return SupportDrift(relativePath: file.relativePath, kind: .missing)
        }
        guard data == Data(file.contents.utf8) else {
            return SupportDrift(relativePath: file.relativePath, kind: .differs)
        }
        if file.isExecutable, !fileManager.isExecutableFile(atPath: url.path) {
            return SupportDrift(relativePath: file.relativePath, kind: .notExecutable)
        }
        return nil
    }
}
