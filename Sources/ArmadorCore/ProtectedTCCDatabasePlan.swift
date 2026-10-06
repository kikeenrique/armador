//
//  ProtectedTCCDatabasePlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The pure parts of `armador sim-grant-microphone`'s macOS 27 path (TC-123 — a CI experiment the owner
//  authorized, pending Codemagic's image fix). Since macOS 27 the per-user `TCC.db` lives in a `tccd`-owned
//  container, `/private/var/containers/Data/ProtectedSystem/<UUID>/Data/Library/Application
//  Support/com.apple.TCC/TCC.db`, which only root can even list. GitHub's macOS 27 image finds it the same
//  way (`configure-tccdb-macos-27.sh` in actions/runner-images): `sudo find` at a fixed depth, and when
//  several match, `sudo lsof -c tccd -Fn` to keep the one `tccd` has open. Apple documents none of this
//  layout. Every command here runs through NON-INTERACTIVE sudo (`sudo -n`): on a host without
//  password-free sudo, sudo refuses at once instead of waiting for a password, and the command stops.
//

import Foundation

public enum ProtectedTCCDatabasePlan {
    /// The folder the per-user database moved under on macOS 27.
    public static let containerBase = "/private/var/containers/Data/ProtectedSystem"

    /// The database's path below one container, as `find -path` matches it.
    public static let containerSuffix = "/Data/Library/Application Support/com.apple.TCC/TCC.db"

    /// The system-wide privacy database (Accessibility lives here), at the same path on every macOS.
    public static let systemDatabasePath = "/Library/Application Support/com.apple.TCC/TCC.db"

    /// `sudo -n /usr/bin/find …`: every per-user database in the container, six levels down
    /// (`<UUID>/Data/Library/Application Support/com.apple.TCC/TCC.db`), exactly as GitHub's script asks.
    public static let findArguments = [
        "-n", "/usr/bin/find", containerBase,
        "-mindepth", "6", "-maxdepth", "6", "-type", "f",
        "-path", "*" + containerSuffix,
        "-print"
    ]

    /// `sudo -n /usr/sbin/lsof -c tccd -Fn`: the files `tccd` has open, one `n<path>` line each.
    public static let lsofArguments = ["-n", "/usr/sbin/lsof", "-c", "tccd", "-Fn"]

    /// `sudo -n /usr/bin/killall tccd`: stop every `tccd` so launchd relaunches it and it re-reads the
    /// databases — a row written while it runs may otherwise sit unseen behind its cache.
    public static let killTCCDArguments = ["-n", "/usr/bin/killall", "tccd"]

    /// `sudo -n /usr/bin/sqlite3 …` running `statement` against `databasePath` (read-only for reads).
    public static func sqliteArguments(databasePath: String, statement: String, readOnly: Bool) -> [String] {
        ["-n", "/usr/bin/sqlite3"]
            + MicrophoneGrantPlan.sqliteArguments(databasePath: databasePath, statement: statement, readOnly: readOnly)
    }

    /// The database paths in `find`'s output: absolute lines ending in the container suffix. Anything
    /// else (a permission complaint, a blank line) is ignored. Sorted, without duplicates.
    public static func databasePaths(fromFindOutput output: String) -> [String] {
        let paths = output
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix(containerBase + "/") && $0.hasSuffix(containerSuffix) }
        return Array(Set(paths)).sorted()
    }

    /// The privacy databases among the files `lsof -Fn` lists: its `n<path>` lines whose path is in the
    /// container and ends in the suffix. Other fields (`p<pid>`, `f<fd>`) and other files are ignored.
    public static func openDatabasePaths(fromLsofOutput output: String) -> [String] {
        let paths = output
            .split(whereSeparator: \.isNewline)
            .filter { $0.hasPrefix("n") }
            .map { String($0.dropFirst()) }
            .filter { $0.hasPrefix(containerBase + "/") && $0.hasSuffix(containerSuffix) }
        return Array(Set(paths)).sorted()
    }

    /// Pick the database to write: none found → `.none`; one found → it (no `lsof` needed); several →
    /// the one `tccd` has open, and `.ambiguous` unless exactly one of them is.
    public static func resolve(candidates: [String], openPaths: [String]) -> ProtectedTCCDatabaseResolution {
        switch candidates.count {
        case 0:
            return .none
        case 1:
            return .one(path: candidates[0])
        default:
            let active = candidates.filter { openPaths.contains($0) }
            guard active.count == 1 else {
                return .ambiguous(candidates: candidates, open: active)
            }
            return .one(path: active[0])
        }
    }

    /// Whether `sudo -n` refused because it would have needed a password (or a terminal to ask for one).
    public static func isPasswordRefusal(_ output: String) -> Bool {
        let text = output.lowercased()
        return text.contains("a password is required") || text.contains("a terminal is required")
    }

    /// Whether `killall` failed only because no `tccd` was running — not an error: launchd starts it on
    /// demand.
    public static func isNoMatchingProcesses(_ output: String) -> Bool {
        output.lowercased().contains("no matching processes")
    }

    /// The command line as logged: `sudo` and its arguments, each argument with a space or a quote put in
    /// double quotes, so a dry run prints something a reader can follow and paste.
    public static func displayCommand(_ arguments: [String]) -> String {
        let shown = (["sudo"] + arguments).map { argument in
            guard argument.isEmpty || argument.contains(where: { " '\"*".contains($0) }) else {
                return argument
            }
            return "\"" + argument.replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        return shown.joined(separator: " ")
    }
}
