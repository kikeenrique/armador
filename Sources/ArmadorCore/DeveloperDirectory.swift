//
//  DeveloperDirectory.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  WHICH Xcode armador runs under. There is exactly ONE answer and armador does not choose it:
//  `DEVELOPER_DIR`, derived by `mise.toml` `[env]` from the branch's `XCODE_VERSION` pin, is
//  REQUIRED. Unset is an error, not a fallback.
//
//  Two shapes were rejected on the way here (2026-09-19), both for the same reason — they left the
//  Xcode UNDETERMINED:
//
//  * `xcode-select -p`. A machine-wide global, shared by every checkout, every agent session and
//    every workflow on the host. A lane that reads it cannot say which of the host's Xcodes it got,
//    and two branches on one machine cannot pin different ones. There is no `xcode-select` shell-out
//    anywhere in armador any more.
//  * A per-command `--developer-dir` option. Explicit, but per INVOCATION: the same lane could be
//    run two ways, a task shim could forget to forward it, and the version would exist in as many
//    places as there were call sites. There is no such option any more either.
//
//  The branch pins every version in one place — `mise.toml` `[env]`, next to `SIM_OS_VERSION` and
//  the device types — and everything else DERIVES from that pin. armador is downstream of it, like
//  every task: it reads the value, reports it, and passes it on. `armador machine`, which both CI
//  services run first in every lane, is where the pin is CHECKED against the Xcode that actually
//  answers (``ToolchainPinCheck``).
//
//  Pure: the environment and a file-exists probe come in, the decision comes out.
//

import Foundation

/// The Xcode developer directory this run is pinned to, and the version pin it was derived from.
public struct DeveloperDirectory: Sendable, Equatable {
    /// The variable every Apple toolchain process reads, derived in `mise.toml` `[env]`.
    public static let variableName = "DEVELOPER_DIR"

    /// The version pin `DEVELOPER_DIR` is derived FROM, carried alongside so a log line can name the
    /// pin rather than only a path.
    public static let versionVariableName = "XCODE_VERSION"

    /// What a `.app` bundle path gains to become a developer directory.
    public static let bundleSuffix = "Contents/Developer"

    /// The file whose presence makes a path a developer directory rather than some folder.
    public static let probeRelativePath = "usr/bin/xcodebuild"

    /// Absolute path, e.g. `/Applications/Xcode-26.6.app/Contents/Developer`.
    public let path: String

    /// `XCODE_VERSION` from the same `[env]` block, or `nil` when the environment carries a
    /// `DEVELOPER_DIR` without one (possible outside `mise run`, and reported as such).
    public let xcodeVersion: String?

    /// How a command names this Xcode in a log line: the pin when there is one, else the bare path.
    public var attribution: String {
        guard let xcodeVersion else {
            return "Xcode at \(path)"
        }
        return "Xcode \(xcodeVersion) (\(Self.versionVariableName) pin) — \(path)"
    }

    /// The variables to hand a child process EXPLICITLY.
    ///
    /// A child already inherits armador's whole environment, so this is belt and braces: a future
    /// call site that builds a child environment from scratch cannot drop the Xcode.
    public var environmentOverride: [String: String] {
        var variables = [Self.variableName: path]
        if let xcodeVersion {
            variables[Self.versionVariableName] = xcodeVersion
        }
        return variables
    }

    public init(path: String, xcodeVersion: String?) {
        self.path = path
        self.xcodeVersion = xcodeVersion
    }

    /// Normalise a raw value: whitespace and newlines trimmed, trailing slashes dropped, and a
    /// `…/Xcode.app` BUNDLE path given the `Contents/Developer` it is missing.
    ///
    /// > Important: a leading `~` is **not** expanded. The locator behind `[env]`
    /// > (``XcodeInstallations``, run as `armador xcode-locate`) emits an absolute
    /// > path, so a `~` here came from something hand-set; it is passed through unchanged so the
    /// > error names the literal value that failed rather than a guess about what it meant.
    ///
    /// - Returns: the normalised path, or `nil` when the value is empty or whitespace only — which
    ///   is what makes an empty `DEVELOPER_DIR` an error rather than "the root directory".
    public static func normalized(_ raw: String?) -> String? {
        guard var path = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !path.isEmpty else {
            return nil
        }
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        if path.hasSuffix(".app") {
            path += "/\(bundleSuffix)"
        }
        return path
    }

    /// The Xcode this run is pinned to. REQUIRED — there is no fallback.
    ///
    /// - Parameters:
    ///   - environment: the process environment, which under `mise run` / `mise exec` carries the
    ///     derived `DEVELOPER_DIR` and the `XCODE_VERSION` it came from.
    ///   - fileExists: probe for a path, injected so either Xcode generation can be described on any
    ///     machine.
    /// - Throws: ``DeveloperDirectoryError/notSet`` when the variable is missing or empty, and
    ///   ``DeveloperDirectoryError/notADeveloperDirectory(path:probedPath:)`` when it names something
    ///   that is not a toolchain.
    public static func required(environment: [String: String],
                                fileExists: (String) -> Bool) throws -> DeveloperDirectory {
        guard let path = normalized(environment[variableName]) else {
            throw DeveloperDirectoryError.notSet
        }
        let probe = "\(path)/\(probeRelativePath)"
        guard fileExists(probe) else {
            throw DeveloperDirectoryError.notADeveloperDirectory(path: path, probedPath: probe)
        }
        // An empty XCODE_VERSION reports as absent rather than blank, for the same reason an empty
        // DEVELOPER_DIR is "not set": a variable present with no value carries no pin.
        let version = environment[versionVariableName]?.trimmingCharacters(in: .whitespacesAndNewlines)
        return DeveloperDirectory(path: path,
                                  xcodeVersion: (version?.isEmpty ?? true) ? nil : version)
    }

    /// Read the environment against the real file system.
    public static func required(environment: [String: String]) throws -> DeveloperDirectory {
        try required(environment: environment) {
            FileManager.default.fileExists(atPath: $0)
        }
    }

    /// The environment to thread onward — this run's Xcode merged over what came in.
    public func merged(into environment: [String: String]) -> [String: String] {
        environment.merging(environmentOverride) { _, pinned in pinned }
    }
}
