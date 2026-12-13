//
//  LeftoverTestProcessPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which processes `armador test-cleanup` ends: what a test step of THIS checkout left running, and
/// nothing else on the machine (`specs/build-and-commands.md` § Tests, *`test-cleanup`*).
///
/// A process is selected when it is an `xcodebuild` / `tuist` / `xcrun` whose arguments name this
/// checkout's workspace or a path in its `build/`, or when its executable lies under one of this
/// checkout's DerivedData build-products directories or its `build/` (the macOS app and the UI-test
/// runner, which the system's test service launches, not xcodebuild). The cleanup's own process and
/// every ancestor of it are never selected, since the cleanup is itself launched from inside the
/// checkout.
public struct LeftoverTestProcessPlan: Equatable, Sendable {
    /// The executables matched by their arguments; `xcrun` is the wrapper `tuist xcodebuild` goes through.
    public static let toolNames: Set<String> = ["xcodebuild", "tuist", "xcrun"]

    /// The selected processes, in `ps` order.
    public let selected: [LeftoverTestProcess]

    /// Select from `table` for the workspace at `workspacePath`, whose DerivedData build products live
    /// in `productsDirectories` (each ending in `/`), sparing `ownPID` and its ancestors.
    ///
    /// `buildDirectory` is the checkout's `build/` (no trailing `/`). A test-without-building run names
    /// no workspace — only its `.xctestproducts` bundle and result bundle, both in that directory — and
    /// runs its products from that bundle, so a tool naming a path in it, or an executable under it, is
    /// selected too.
    public init(table: [ProcessTableEntry],
                workspacePath: String,
                buildDirectory: String,
                productsDirectories: [String],
                ownPID: Int32) {
        let spared = Self.lineage(of: ownPID, in: table)
        let products = productsDirectories + (buildDirectory.isEmpty ? [] : [buildDirectory + "/"])
        selected = table.compactMap { entry in
            guard !spared.contains(entry.pid) else {
                return nil
            }
            if Self.toolNames.contains(entry.executableName) {
                if Self.namesArgument(workspacePath, in: entry.command) {
                    return LeftoverTestProcess(entry: entry, reason: .namesWorkspace)
                }
                if Self.namesArgument(buildDirectory, in: entry.command) {
                    return LeftoverTestProcess(entry: entry, reason: .namesBuildDirectory)
                }
            }
            if products.contains(where: { entry.command.hasPrefix($0) }) {
                return LeftoverTestProcess(entry: entry, reason: .builtProduct)
            }
            return nil
        }
    }

    /// `pid` and every ancestor of it `table` can reach, stopping at a parent it does not list or at a
    /// loop.
    public static func lineage(of pid: Int32, in table: [ProcessTableEntry]) -> Set<Int32> {
        let parents = Dictionary(table.map { ($0.pid, $0.parentPID) }) { first, _ in first }
        var lineage: Set<Int32> = [pid]
        var current = pid
        while let parent = parents[current], parent > 0, lineage.insert(parent).inserted {
            current = parent
        }
        return lineage
    }

    /// Whether `command` carries `path` as a whole argument: preceded by the start, a space or `=`
    /// (`-workspace=<path>`), and followed by the end, a space or `/`. A longer path that merely contains
    /// it — another checkout at `<elsewhere><path>`, or `<path>.bak` — does not count.
    public static func namesArgument(_ path: String, in command: String) -> Bool {
        guard !path.isEmpty else {
            return false
        }
        var searchStart = command.startIndex
        while let range = command.range(of: path, range: searchStart ..< command.endIndex) {
            let before = range.lowerBound == command.startIndex ? nil : command[command.index(before: range.lowerBound)]
            let after = range.upperBound == command.endIndex ? nil : command[range.upperBound]
            let openOK = before == nil || before == " " || before == "="
            let closeOK = after == nil || after == " " || after == "/"
            if openOK, closeOK {
                return true
            }
            searchStart = command.index(after: range.lowerBound)
        }
        return false
    }

    /// The processes of `ended` still in `table` — the same pid running the same command line, so a
    /// pid the system reused for another program is not mistaken for a survivor.
    public static func survivors(of ended: [LeftoverTestProcess], in table: [ProcessTableEntry]) -> [LeftoverTestProcess] {
        let running = Set(table.map { "\($0.pid) \($0.command)" })
        return ended.filter { running.contains("\($0.entry.pid) \($0.entry.command)") }
    }
}
