//
//  RoadmapRotation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A rotation at a branch's close-out moves a board's history into a frozen chunk,
//  `archive/<board>/<id>.md`: the done items (each with its continuation lines) and the log's whole
//  narrative, everything after its preamble — the lines before its first `## ` heading. Open items
//  stay where they are, byte for byte. The archive folder's README gains one line per chunk, and the
//  live board carries one link to that README under its title. When no open item is left the feature
//  is finished: the chunk also keeps the frontmatter and the rest of the board's text, and the live
//  board and log are removed, so the whole history lives under `archive/<board>/`. Removing them
//  would leave links to them dead, so every link in the chunk and the README that names them is
//  re-pointed into the chunk (``RoadmapInboundLinks``); the command does the same for other files.
//
//  A board reopened after a rotation and closed again under the same id continues its chunk rather
//  than refusing: the new history is appended under `## Continued — <date>`, the chunk's earlier text
//  stays as written, and the README's line for the id is replaced, not repeated.
//

import Foundation

/// What `armador roadmap rotate <board> <id>` writes, computed from the files' texts with no I/O.
public struct RoadmapRotation: Equatable, Sendable {
    /// The board's file stem.
    public let board: String
    /// The work id, a branch's or a task's, the chunk is named after.
    public let id: String
    /// The rotation date, UTC `YYYY-MM-DD`.
    public let date: String
    /// The frontmatter's `feature`, or the board's stem.
    public let feature: String
    /// The number of done items moved (a nested done item rides with its parent).
    public let itemsMoved: Int
    /// The number of `## ` sections of log narrative moved.
    public let logSectionsMoved: Int
    /// The number of log lines moved.
    public let logLinesMoved: Int
    /// The open items left on the board.
    public let openItemsLeft: Int
    /// Whether the archive link was added under the board's title.
    public let linkInserted: Bool
    /// Whether the archive README is new.
    public let readmeCreated: Bool
    /// Whether the chunk already existed and this rotation appends a continuation to it.
    public let continued: Bool
    /// Whether the README's existing line for the id is replaced rather than a line appended.
    public let readmeLineReplaced: Bool
    /// Whether the board has a `<board>.log.md`.
    public let hasLog: Bool
    /// The board's new text, or `nil` when the feature is finished and the board is removed.
    public let boardText: String?
    /// The log's new text, or `nil` when there is no log or the feature is finished and it is removed.
    public let logText: String?
    /// The chunk's text.
    public let chunkText: String
    /// The archive README's full new text.
    public let readmeText: String
    /// The line this rotation writes to the README: appended, or in place of the id's existing line.
    public let readmeLine: String
    /// The links in the chunk and the README re-pointed because the live files are removed, with
    /// paths relative to the roadmap folder; empty unless the feature is finished.
    public let relinks: [RoadmapInboundRewrite]

    /// Whether no open item is left, so the live board and log are removed.
    public var finished: Bool {
        boardText == nil
    }

    /// The chunk's path, relative to the roadmap folder.
    public var chunkPath: String {
        Self.chunkPath(board: board, id: id)
    }

    /// The archive README's path, relative to the roadmap folder.
    public var readmePath: String {
        Self.readmePath(board: board)
    }

    /// Plan the rotation of `board` for `id`: `boardText` is `<board>.md`, `logText` `<board>.log.md`
    /// (`nil` when there is none), `readmeText` the archive README (`nil` when there is none), and
    /// `existingChunk` the text of `archive/<board>/<id>.md` (`nil` when there is none). An existing
    /// chunk is continued when it is this board's chunk for `id`, and refused otherwise.
    public init(board: String,
                id: String,
                date: String,
                boardText: String,
                logText: String?,
                readmeText: String?,
                existingChunk: String?) throws {
        guard RoadmapBranchId.isValid(id) else {
            throw RoadmapRotationError.invalidId(id)
        }
        guard Self.isBoardStem(board) else {
            throw RoadmapRotationError.unknownBoard(board)
        }
        if let existingChunk, !Self.isContinuable(existingChunk, id: id) {
            throw RoadmapRotationError.chunkExists(Self.chunkPath(board: board, id: id))
        }
        let lines = Self.lines(of: boardText)
        let frontmatter = RoadmapFrontmatter.parse(lines: lines)
        let blocks = RoadmapDoneItems.blocks(in: lines, from: frontmatter.bodyStart)
        let log = logText.map(RoadmapLogSplit.init(text:))
        let logBody = log?.body ?? []
        guard !blocks.isEmpty || !logBody.isEmpty else {
            throw RoadmapRotationError.nothingToMove(board)
        }

        self.board = board
        self.id = id
        self.date = date
        feature = frontmatter.fields["feature"] ?? board
        itemsMoved = blocks.count
        logSectionsMoved = log?.sections ?? 0
        logLinesMoved = logBody.count
        hasLog = logText != nil

        let kept = Self.removing(blocks, from: lines)
        let remaining = RoadmapBoard.parse(slug: board, text: kept.joined(separator: "\n"), shipped: false)
        openItemsLeft = remaining.pending
        let finished = remaining.pending == 0
        let link = Self.archiveLink(board: board)
        let alreadyLinked = kept.contains { $0.contains(Self.archiveLinkTarget(board: board)) }
        linkInserted = !finished && !alreadyLinked

        if finished {
            self.boardText = nil
            self.logText = nil
        } else {
            let linked = linkInserted ? Self.inserting(link, under: kept, from: frontmatter.bodyStart) : kept
            self.boardText = linked.joined(separator: "\n")
            self.logText = log.map { $0.keptText(original: logText ?? "") }
        }
        // The chunk sits in archive/<board>/, so moved text has its relative links recomputed from there.
        let chunkFolder = "archive/\(board)"
        let items = RoadmapLinkRebase.rebase(blocks.flatMap { Self.dedented(Array(lines[$0])) }, into: chunkFolder)
        let rest = finished ? Self.leftover(kept, from: frontmatter.bodyStart, board: board) : []
        let leftover = RoadmapLinkRebase.rebase(rest, into: chunkFolder)
        let movedLog = RoadmapLinkRebase.rebase(logBody, into: chunkFolder)
        let keptFrontmatter = finished ? Array(lines[0 ..< frontmatter.bodyStart]) : []
        let chunk: String
        if let existingChunk {
            let sections = Self.continuationSections(id: id, date: date, items: items, leftover: leftover, log: movedLog)
            chunk = Self.continuation(of: existingChunk, frontmatter: keptFrontmatter, sections: sections)
        } else {
            let heading = Self.chunkHeading(feature: feature, id: id, date: date, frontmatter: keptFrontmatter)
            chunk = Self.chunk(heading: RoadmapLinkRebase.rebase(heading, into: chunkFolder),
                               items: items,
                               leftover: leftover,
                               log: movedLog)
        }
        continued = existingChunk != nil
        let firstDate = continued ? Self.firstDate(of: id, in: readmeText) : nil
        readmeLine = Self.readmeLine(id: id,
                                     date: firstDate ?? date,
                                     continuedOn: firstDate == nil ? nil : date,
                                     items: continued ? Self.itemCount(chunk: chunk) : blocks.count,
                                     finished: finished)
        readmeCreated = readmeText == nil
        readmeLineReplaced = firstDate != nil
        let readme = readmeLineReplaced
            ? Self.readme(existing: readmeText ?? "", replacingLineOf: id, with: readmeLine)
            : Self.readme(existing: readmeText, feature: feature, board: board, line: readmeLine)
        let targets = finished ? Self.removedFileTargets(board: board, id: id, hasLog: logText != nil, folder: "") : [:]
        let chunkPath = Self.chunkPath(board: board, id: id)
        let readmePath = Self.readmePath(board: board)
        let written = [(path: chunkPath, text: chunk), (path: readmePath, text: readme)]
        let relinked = RoadmapInboundLinks.rewrite(written, targets: targets)
        chunkText = relinked.first { $0.path == chunkPath }?.text ?? chunk
        self.readmeText = relinked.first { $0.path == readmePath }?.text ?? readme
        relinks = relinked.flatMap(\.rewrites)
    }

    /// What a finished rotation removes, mapped to what replaces it: `<board>.md` to the chunk and
    /// `<board>.log.md` (when there is one) to the chunk's log heading. Paths are relative to the
    /// repo when `folder` is the roadmap folder's repo path, or to the roadmap folder when it is empty.
    public static func removedFileTargets(board: String, id: String, hasLog: Bool, folder: String) -> [String: String] {
        let prefix = folder.isEmpty || folder == "." ? "" : (folder.hasSuffix("/") ? folder : folder + "/")
        let chunk = prefix + chunkPath(board: board, id: id)
        var targets = [prefix + "\(board).md": chunk]
        if hasLog {
            targets[prefix + "\(board).log.md"] = chunk + "#" + logAnchor
        }
        return targets
    }

    /// `text` split on `\n`, carriage returns dropped, so the last element is what follows the final newline.
    public static func lines(of text: String) -> [Substring] {
        text.replacingOccurrences(of: "\r\n", with: "\n").split(separator: "\n", omittingEmptySubsequences: false)
    }

    /// `date` as UTC `YYYY-MM-DD`, the date a README line records.
    public static func utcDate(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? calendar.timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        func padded(_ value: Int?, _ width: Int) -> String {
            let text = String(value ?? 0)
            return String(repeating: "0", count: max(width - text.count, 0)) + text
        }
        return "\(padded(parts.year, 4))-\(padded(parts.month, 2))-\(padded(parts.day, 2))"
    }

    /// `archive/<board>/<id>.md`.
    public static func chunkPath(board: String, id: String) -> String {
        "archive/\(board)/\(id).md"
    }

    /// `archive/<board>/README.md`.
    public static func readmePath(board: String) -> String {
        "archive/\(board)/\(RoadmapArchiveFolder.indexName)"
    }

    /// Whether `board` names a board file directly in the roadmap folder: a bare stem, not a log.
    public static func isBoardStem(_ board: String) -> Bool {
        !board.isEmpty && !board.contains("/") && !board.hasPrefix(".") && !board.hasSuffix(".md")
            && !board.hasSuffix(".log")
    }

    /// `lines` without the `blocks` (sorted, disjoint). Where a removal leaves two blank lines meeting,
    /// one goes, and a file that ended in a newline ends in exactly one.
    static func removing(_ blocks: [Range<Int>], from lines: [Substring]) -> [Substring] {
        guard !blocks.isEmpty else {
            return lines
        }
        var kept: [Substring] = []
        var index = 0
        var next = 0
        var seam = false
        while index < lines.count {
            if next < blocks.count, blocks[next].contains(index) {
                index = blocks[next].upperBound
                next += 1
                seam = true
                continue
            }
            let line = lines[index]
            index += 1
            let doubled = RoadmapDoneItems.isBlank(line) && kept.last.map(RoadmapDoneItems.isBlank) == true
            if seam, doubled {
                seam = false
                continue
            }
            seam = false
            kept.append(line)
        }
        if lines.last?.isEmpty == true {
            while kept.count > 1, kept.last.map(RoadmapDoneItems.isBlank) == true {
                kept.removeLast()
            }
            kept.append("")
        }
        return kept
    }

    /// `lines` with `link` inserted under the first `# ` title at or after `bodyStart` (or at
    /// `bodyStart` when there is none), set off by blank lines.
    static func inserting(_ link: String, under lines: [Substring], from bodyStart: Int) -> [Substring] {
        let title = lines[bodyStart...].firstIndex { $0.hasPrefix("# ") }
        var result = lines
        let position = title.map { $0 + 1 } ?? bodyStart
        var insertion: [Substring] = title == nil ? [Substring(link), ""] : ["", Substring(link)]
        if title != nil, position < lines.count, !RoadmapDoneItems.isBlank(lines[position]) {
            insertion.append("")
        }
        result.insert(contentsOf: insertion, at: min(position, result.count))
        return result
    }

    /// `block` with its first line's indentation removed from every line that carries it.
    static func dedented(_ block: [Substring]) -> [Substring] {
        guard let first = block.first else {
            return []
        }
        let prefix = first.prefix { $0 == " " || $0 == "\t" }
        guard !prefix.isEmpty else {
            return block
        }
        return block.map { $0.hasPrefix(prefix) ? $0.dropFirst(prefix.count) : $0 }
    }

    /// The files this rotation removes, each mapped to what replaces it (``removedFileTargets(board:id:hasLog:folder:)``);
    /// empty when the feature continues and nothing is removed.
    public func removedFileTargets(folder: String) -> [String: String] {
        finished ? Self.removedFileTargets(board: board, id: id, hasLog: hasLog, folder: folder) : [:]
    }
}
