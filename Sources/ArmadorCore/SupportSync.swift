//
//  SupportSync.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Writes the generated files into an app, and tells whether the app's copies are current.
public enum SupportSync {
    /// What to tell someone whose generated files drifted.
    public static let remedy = """
    These files are generated: run `mise install` (its postinstall hook runs `armador support-write`) \
    and commit the result. After a pin bump, the bump and this diff belong in one commit.
    """

    /// Writes every file under `root`, creating folders as needed, and returns the paths whose
    /// contents or permissions changed.
    @discardableResult
    public static func write(_ files: [GeneratedFile],
                             root: URL,
                             fileManager: FileManager = .default) throws -> [String] {
        var written: [String] = []
        for file in files where drift(of: file, root: root, fileManager: fileManager) != nil {
            let url = root.appendingPathComponent(file.relativePath)
            try fileManager.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(file.contents.utf8).write(to: url, options: .atomic)
            let permissions = file.isExecutable ? 0o755 : 0o644
            try fileManager.setAttributes([.posixPermissions: permissions], ofItemAtPath: url.path)
            written.append(file.relativePath)
        }
        return written
    }

    /// Every file under `root` that is missing, differs, or lost its executable bit.
    public static func drift(_ files: [GeneratedFile], root: URL, fileManager: FileManager = .default) -> [SupportDrift] {
        files.compactMap { drift(of: $0, root: root, fileManager: fileManager) }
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
