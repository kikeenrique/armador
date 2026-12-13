//
//  BuildEnvironment.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The variables `BUILD_ENV` adds to the environment of every `tuist` and `xcodebuild` armador starts,
/// and of nothing else.
///
/// An app's manifest can read a variable that must hold during those launches but not during the app's
/// other command-line builds, so it cannot live in `[env]` under its own name; `BUILD_ENV` carries it
/// as `NAME=value` pairs. ``Shell`` applies it where it launches a child, the one chokepoint every
/// `tuist` and `xcodebuild` launch passes through.
public enum BuildEnvironment {
    /// The variable that holds the pairs.
    public static let variable = "BUILD_ENV"
    /// The programs whose launches receive the pairs, matched on the executable's last path component
    /// so `xcodebuild` by absolute path counts too.
    public static let programs: Set<String> = ["xcodebuild", "tuist"]

    /// The pairs `value` lists: space-separated `NAME=value` entries, each split at its first `=`, the
    /// later of two same-named entries winning. Unset or blank adds nothing. An entry without `=` or
    /// with an empty name throws ``BuildEnvironmentError`` naming every such entry, rather than being
    /// dropped and leaving the build in a state nobody asked for.
    public static func parse(_ value: String?) throws(BuildEnvironmentError) -> [String: String] {
        guard let value else {
            return [:]
        }
        var pairs: [String: String] = [:]
        var invalid: [String] = []
        for entry in value.split(whereSeparator: \.isWhitespace).map(String.init) {
            guard let equals = entry.firstIndex(of: "="), equals != entry.startIndex else {
                invalid.append(entry)
                continue
            }
            pairs[String(entry[..<equals])] = String(entry[entry.index(after: equals)...])
        }
        guard invalid.isEmpty else {
            throw BuildEnvironmentError(invalidEntries: invalid)
        }
        return pairs
    }

    /// The error `environment`'s `BUILD_ENV` would raise at the first `tuist` or `xcodebuild` launch, or
    /// nil when it parses; `armador machine` reports it before any build starts.
    public static func problem(environment: [String: String]) -> BuildEnvironmentError? {
        do {
            _ = try parse(environment[variable])
            return nil
        } catch {
            return error
        }
    }

    /// Whether a launch of `executable` (a name or a path) receives the pairs.
    public static func applies(to executable: String) -> Bool {
        programs.contains((executable as NSString).lastPathComponent)
    }

    /// The variables a launch of `executable` adds, read from `environment`'s `BUILD_ENV`: the parsed
    /// pairs for `tuist` and `xcodebuild`, nothing for any other program.
    public static func additions(for executable: String,
                                 environment: [String: String] = ProcessInfo.processInfo.environment) throws
        -> [String: String] {
        guard applies(to: executable) else {
            return [:]
        }
        return try parse(environment[variable])
    }
}
