//
//  RoadmapRotateCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador roadmap rotate <board> <id>` — at a branch's close-out, moves the board's done items and
/// its log narrative into `archive/<board>/<id>.md`, continuing that chunk when the board was reopened
/// under the same id. The plan is ArmadorCore's `RoadmapRotation`; this reads the files, writes or
/// removes them, and prints the plan. When the feature is finished it also re-points the links other
/// Markdown files hold to the removed board and log (`RoadmapInboundLinks`). It never runs git to
/// change anything — it only lists the tracked files; the session stages and commits.
struct RoadmapRotateCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "rotate",
        abstract: "Move a board's done items and log narrative into archive/<board>/<id>.md (--dry-run writes nothing)."
    )

    @Argument(help: "The board's file stem under the roadmap folder (source-comments).")
    var board: String

    @Argument(help: "The work id the chunk is named after, a branch's or a task's: FEAT-NNNN, FIX-NNNN, TASK-NNNN or ADR-NNNN.")
    var id: String

    @Option(name: .long, help: "The roadmap folder, relative to the repo root or absolute.")
    var directory: String = RoadmapFolder.standard

    @Flag(name: .long, help: "Print what would move and write nothing.")
    var dryRun: Bool = false

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("roadmap rotate: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        let folder: URL
        do throws(RoadmapFolderError) {
            folder = try RoadmapFolder.locate(directory, root: root)
        } catch {
            try CheckFailure.stop([error.message])
        }
        do {
            let rotation = try plan(in: folder)
            let inbound = try await inboundFiles(for: rotation, root: root)
            for line in rotation.summaryLines(dryRun: dryRun, inbound: inbound.flatMap(\.rewrites)) {
                ArmadorLog.output.info("\(line)")
            }
            if !dryRun {
                try apply(rotation, in: folder)
                for file in inbound {
                    try file.text.write(to: root.appendingPathComponent(file.path), atomically: true, encoding: .utf8)
                }
            }
        } catch let error as RoadmapRotationError {
            ArmadorLog.diagnostics.error("\(error.message)")
            throw ExitCode(error.exitCode)
        } catch let error as MarkdownSpanCheckError {
            ArmadorLog.diagnostics.error("roadmap rotate: cannot read the Markdown that may link the board (\(error.message))")
            throw ExitCode(error.exitCode)
        }
    }

    /// Read the board, its log, its archive README and any chunk already there, and plan the rotation.
    private func plan(in folder: URL) throws -> RoadmapRotation {
        let boardURL = folder.appendingPathComponent("\(board).md")
        guard RoadmapRotation.isBoardStem(board), FileManager.default.fileExists(atPath: boardURL.path) else {
            throw RoadmapRotationError.unknownBoard(board)
        }
        let chunk = folder.appendingPathComponent(RoadmapRotation.chunkPath(board: board, id: id))
        return try RoadmapRotation(board: board,
                                   id: id,
                                   date: RoadmapRotation.utcDate(Date()),
                                   boardText: String(contentsOf: boardURL, encoding: .utf8),
                                   logText: read(folder.appendingPathComponent("\(board).log.md")),
                                   readmeText: read(folder.appendingPathComponent(RoadmapRotation.readmePath(board: board))),
                                   existingChunk: read(chunk))
    }

    /// The other Markdown files whose links name the board or log a finished rotation removes, with
    /// those links re-pointed; none when the feature continues. Paths are relative to the repo root,
    /// the current directory.
    private func inboundFiles(for rotation: RoadmapRotation, root: URL) async throws -> [RoadmapInboundFile] {
        let folder = RoadmapFolder.rootRelativePath(directory, root: root)
        let targets = rotation.removedFileTargets(folder: folder)
        guard !targets.isEmpty else {
            return []
        }
        let written = [rotation.chunkPath, rotation.readmePath].map { "\(folder)/\($0)" }
        let paths = try await RoadmapInboundLinks.scannedPaths(tracked: trackedMarkdown(),
                                                               roadmapFiles: MarkdownSpanCheckFiles.files(in: [folder]),
                                                               excluding: Set(targets.keys).union(written))
        let texts = try MarkdownSpanCheckFiles.texts(of: paths)
        return RoadmapInboundLinks.rewrite(texts, targets: targets)
    }

    /// Every tracked `*.md` file, as `git ls-files` lists them from the repo root.
    private func trackedMarkdown() async throws(MarkdownSpanCheckError) -> [String] {
        do {
            let output = try await Shell.run("git",
                                             MarkdownSpanCheckFiles.gitArguments,
                                             echo: false,
                                             stream: false,
                                             mergeStandardError: false)
            return MarkdownSpanCheckFiles.tracked(gitOutput: output)
        } catch let error as CommandError {
            throw .trackedFiles("git ls-files exited \(error.exitCode)")
        } catch {
            throw .trackedFiles("cannot run git ls-files: \(error.localizedDescription)")
        }
    }

    /// Write the chunk and the README, then update or remove the live board and log.
    private func apply(_ rotation: RoadmapRotation, in folder: URL) throws {
        let manager = FileManager.default
        let archive = folder.appendingPathComponent("archive/\(board)")
        try manager.createDirectory(at: archive, withIntermediateDirectories: true)
        try rotation.chunkText.write(to: folder.appendingPathComponent(rotation.chunkPath), atomically: true, encoding: .utf8)
        try rotation.readmeText.write(to: folder.appendingPathComponent(rotation.readmePath), atomically: true, encoding: .utf8)
        let boardURL = folder.appendingPathComponent("\(board).md")
        let logURL = folder.appendingPathComponent("\(board).log.md")
        if let text = rotation.boardText {
            try text.write(to: boardURL, atomically: true, encoding: .utf8)
        } else {
            try manager.removeItem(at: boardURL)
        }
        guard rotation.hasLog else {
            return
        }
        if let text = rotation.logText {
            try text.write(to: logURL, atomically: true, encoding: .utf8)
        } else {
            try manager.removeItem(at: logURL)
        }
    }

    /// The file's text, or `nil` when it does not exist.
    private func read(_ url: URL) throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return try String(contentsOf: url, encoding: .utf8)
    }
}
