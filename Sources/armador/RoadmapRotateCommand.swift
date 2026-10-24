//
//  RoadmapRotateCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador roadmap rotate <board> <id>` — at a branch's close-out, moves the board's done items and
/// its log narrative into `archive/<board>/<id>.md`. The plan is ArmadorCore's `RoadmapRotation`; this
/// reads the files, writes or removes them, and prints the plan. It never runs git: the session stages
/// and commits.
struct RoadmapRotateCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "rotate",
        abstract: "Move a board's done items and log narrative into archive/<board>/<id>.md (--dry-run writes nothing)."
    )

    @Argument(help: "The board's file stem under the roadmap folder (source-comments).")
    var board: String

    @Argument(help: "The branch id the chunk is named after: FEAT-NNNN, FIX-NNNN, TASK-NNNN or ADR-NNNN.")
    var id: String

    @Option(name: .long, help: "The roadmap folder, relative to the repo root.")
    var directory: String = "documentation/roadmap"

    @Flag(name: .long, help: "Print what would move and write nothing.")
    var dryRun: Bool = false

    func run() throws {
        let folder = ReleaseLayout.fromEnvironment().root.appendingPathComponent(directory)
        do {
            let rotation = try plan(in: folder)
            for line in rotation.summaryLines(dryRun: dryRun) {
                ArmadorLog.output.info("\(line)")
            }
            if !dryRun {
                try apply(rotation, in: folder)
            }
        } catch let error as RoadmapRotationError {
            ArmadorLog.diagnostics.error("\(error.message)")
            throw ExitCode(error.exitCode)
        }
    }

    /// Read the board, its log and its archive README, and plan the rotation.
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
                                   chunkExists: FileManager.default.fileExists(atPath: chunk.path))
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
