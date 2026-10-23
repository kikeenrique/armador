//
//  RoadmapCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador roadmap` — reads the roadmap folders and prints ArmadorCore's `RoadmapReport`, raw: the
/// view is a generated page whose columns are its format (specs/build-and-commands.md § Style, docs,
/// housekeeping).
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
