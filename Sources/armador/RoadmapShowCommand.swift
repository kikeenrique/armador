//
//  RoadmapShowCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador roadmap show` — reads the roadmap folders and prints ArmadorCore's `RoadmapReport`, raw:
/// the view is a generated page whose columns are its format (specs/build-and-commands.md § Style,
/// docs, housekeeping). Warnings exit 1, and so does a folder that does not exist.
struct RoadmapShowCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "show",
        abstract: "Print the roadmap board and dependency order (--open: every open item by state tag); warnings exit 1."
    )

    @Flag(name: .long, help: "List every open item of the active boards, grouped by state tag, instead of the board.")
    var open: Bool = false

    @Option(name: .long, help: "The roadmap folder, relative to the repo root or absolute.")
    var directory: String = RoadmapFolder.standard

    func run() throws {
        let report = try report(root: ReleaseLayout.fromEnvironment().root)
        let lines = open ? report.openLines : report.boardLines
        print(lines.joined(separator: "\n"))
        if !report.warnings.isEmpty {
            throw ExitCode(1)
        }
    }

    /// The report over the boards of the repository at `root`.
    func report(root: URL) throws -> RoadmapReport {
        let folder: URL
        do throws(RoadmapFolderError) {
            folder = try RoadmapFolder.locate(directory, root: root)
        } catch {
            try CheckFailure.stop([error.message])
        }
        let archive = folder.appendingPathComponent("archive")
        var archiveFolders: [String: [String: String]] = [:]
        for name in try subfolders(of: archive) {
            archiveFolders[name] = try boardFiles(in: archive.appendingPathComponent(name))
        }
        return try RoadmapReport(activeFiles: boardFiles(in: folder),
                                 shippedFiles: boardFiles(in: archive),
                                 archiveFolders: archiveFolders,
                                 folder: directory)
    }

    /// Every `*.md` file directly in `directory`, by name; none when the directory does not exist.
    private func boardFiles(in directory: URL) throws -> [String: String] {
        guard isDirectory(directory) else {
            return [:]
        }
        var files: [String: String] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) where name.hasSuffix(".md") {
            let url = directory.appendingPathComponent(name)
            guard !isDirectory(url) else {
                continue
            }
            files[name] = try String(contentsOf: url, encoding: .utf8)
        }
        return files
    }

    /// The names of the folders directly in `directory`; none when it does not exist.
    private func subfolders(of directory: URL) throws -> [String] {
        guard isDirectory(directory) else {
            return []
        }
        return try FileManager.default
            .contentsOfDirectory(atPath: directory.path)
            .filter { !$0.hasPrefix(".") && isDirectory(directory.appendingPathComponent($0)) }
    }

    /// Whether `url` is an existing directory.
    private func isDirectory(_ url: URL) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder) && isFolder.boolValue
    }
}
