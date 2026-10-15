//
//  RoadmapCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador roadmap [--open]` — print the roadmap view over `documentation/roadmap/<feature>.md` and
//  `archive/<feature>.md`: the board grouped by status with per-state counts and the dependency
//  order, or with `--open` every open item grouped by its state tag. It reads only; it writes and
//  commits nothing. The parsing, ordering, validation and rendering are ArmadorCore (`RoadmapReport`
//  and the `Roadmap*` types); this command reads the two folders and prints.
//
//  The view is printed raw, without the logger's timestamp: it is a generated page whose columns are
//  the format, the same lines the board view has always printed. Any warning — an unknown
//  `depends_on`, a done board left unarchived, a dependency cycle, an open item without a valid state
//  tag — is listed at the end and exits 1.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct RoadmapCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "roadmap",
        abstract: "Print the roadmap board and dependency order (--open: every open item by state tag); warnings exit 1."
    )

    @Flag(name: .long, help: "List every open item of the active boards, grouped by state tag, instead of the board.")
    var open: Bool = false

    @Option(name: .long, help: "The roadmap folder, relative to the repo root.")
    var directory: String = "documentation/roadmap"

    func run() throws {
        let root = ReleaseLayout.fromEnvironment().root
        let folder = root.appendingPathComponent(directory)
        let report = try RoadmapReport(activeFiles: boardFiles(in: folder),
                                       shippedFiles: boardFiles(in: folder.appendingPathComponent("archive")))
        let lines = open ? report.openLines : report.boardLines
        print(lines.joined(separator: "\n"))
        if !report.warnings.isEmpty {
            throw ExitCode(1)
        }
    }

    /// Every `*.md` file directly in `directory`, by name; none when the directory does not exist.
    private func boardFiles(in directory: URL) throws -> [String: String] {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            return [:]
        }
        var files: [String: String] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) where name.hasSuffix(".md") {
            let url = directory.appendingPathComponent(name)
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), !isFolder.boolValue else {
                continue
            }
            files[name] = try String(contentsOf: url, encoding: .utf8)
        }
        return files
    }
}
