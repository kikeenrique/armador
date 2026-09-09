//
//  ProcessRow.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One line of `ps`, parsed — the shape the inactivity watchdog needs to answer "is xcodebuild's
//  process tree still doing something?" before it decides the host has died (TC-72).
//
//  Pure: the argument vector, the parsing and the descendant walk are all decided here and unit-tested
//  against captured `ps` output. Running `ps` is the command layer's — see `DescendantScan` in the
//  `armador` target.
//

import Foundation

/// A process as `ps -Ao pid=,ppid=,etime=,command=` reports it.
public struct ProcessRow: Sendable, Equatable {
    /// The `ps` argument vector this type parses. Headerless (`=` suffixes) so there is no header row
    /// to skip, and `etime` is included because a collector's AGE is the number a deferral line has to
    /// print — the watchdog only looks at the tree once silence has already accumulated, so the
    /// silence it is covering is not the same thing as how long the child has run.
    public static let listArguments = ["-Ao", "pid=,ppid=,etime=,command="]

    /// The process id.
    public let pid: Int32

    /// The parent process id.
    public let parent: Int32

    /// How long the process has been running, in seconds.
    public let elapsed: TimeInterval

    /// The full command line, whitespace as `ps` printed it.
    public let command: String

    public init(pid: Int32, parent: Int32, elapsed: TimeInterval, command: String) {
        self.pid = pid
        self.parent = parent
        self.elapsed = elapsed
        self.command = command
    }

    /// Parse a headerless `ps` listing. Anything unparseable is dropped rather than thrown on: this
    /// runs while a lane is being killed, and one odd row must never cost the whole scan.
    public static func parse(_ output: String) -> [ProcessRow] {
        output.split(whereSeparator: \.isNewline).compactMap { parseLine(String($0)) }
    }

    /// Every process below `pid`, transitively. xcodebuild's collector is a grandchild in practice
    /// (`xcodebuild` → `simctl` → …), so a one-level `pgrep -P` view would miss it.
    public static func descendants(of pid: Int32, in rows: [ProcessRow]) -> [ProcessRow] {
        let children = Dictionary(grouping: rows, by: \.parent)
        var found: [ProcessRow] = []
        var frontier = children[pid] ?? []
        var seen: Set<Int32> = [pid]
        while let row = frontier.popLast() {
            guard seen.insert(row.pid).inserted else {
                continue // A pid cycle cannot happen, but a truncated `ps` read must not spin forever.
            }
            found.append(row)
            frontier.append(contentsOf: children[row.pid] ?? [])
        }
        return found
    }

    /// `[[dd-]hh:]mm:ss` — `ps`' elapsed-time format, in seconds. `nil` when it is not that shape.
    public static func seconds(fromElapsed raw: String) -> TimeInterval? {
        let dayParts = raw.split(separator: "-", maxSplits: 1)
        guard let clock = dayParts.last else {
            return nil
        }
        var days: TimeInterval = 0
        if dayParts.count == 2 {
            guard let parsed = TimeInterval(dayParts[0]) else {
                return nil
            }
            days = parsed
        }
        let fields = clock.split(separator: ":")
        guard (2 ... 3).contains(fields.count) else {
            return nil
        }
        var clockSeconds: TimeInterval = 0
        for field in fields {
            guard let value = TimeInterval(field) else {
                return nil
            }
            clockSeconds = clockSeconds * 60 + value
        }
        return days * 86400 + clockSeconds
    }

    private static func parseLine(_ line: String) -> ProcessRow? {
        let fields = line.split(maxSplits: 3, whereSeparator: \.isWhitespace)
        guard fields.count == 4,
              let pid = Int32(fields[0]),
              let parent = Int32(fields[1]),
              let elapsed = seconds(fromElapsed: String(fields[2])) else {
            return nil
        }
        return ProcessRow(pid: pid, parent: parent, elapsed: elapsed, command: String(fields[3]))
    }
}
