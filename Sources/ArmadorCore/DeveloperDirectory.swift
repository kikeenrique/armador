//
//  DeveloperDirectory.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The Xcode developer directory this run is pinned to, and the version pin it was derived from.
///
/// armador chooses no Xcode: `DEVELOPER_DIR`, which `armador xcode-pin` derives from the branch's
/// `XCODE_VERSION` pin into `.env.local`, is required, and unset is an error rather than a fallback
/// to `xcode-select`. `armador machine` checks the pin against the Xcode that answers
/// (``ToolchainPinCheck``). See `specs/build-and-commands.md` § The Xcode pin: `xcode-pin` and
/// `xcode-locate`; why there is no fallback: ADR-0007.
public struct DeveloperDirectory: Sendable, Equatable {
    /// The variable every Apple toolchain process reads.
    public static let variableName = "DEVELOPER_DIR"

    /// The version pin `DEVELOPER_DIR` is derived from, carried so a log line can name the pin
    /// rather than only a path.
    public static let versionVariableName = "XCODE_VERSION"

    /// What a `.app` bundle path gains to become a developer directory.
    public static let bundleSuffix = "Contents/Developer"

    /// The file whose presence makes a path a developer directory rather than some folder.
    public static let probeRelativePath = "usr/bin/xcodebuild"

    /// Absolute path, e.g. `/Applications/Xcode-26.6.app/Contents/Developer`.
    public let path: String

    /// `XCODE_VERSION`, or `nil` when the environment carries a `DEVELOPER_DIR` without one
    /// (possible outside `mise run`).
    public let xcodeVersion: String?

    /// How a command names this Xcode in a log line: the pin when there is one, else the bare path.
    public var attribution: String {
        guard let xcodeVersion else {
            return "Xcode at \(path)"
        }
        return "Xcode \(xcodeVersion) (\(Self.versionVariableName) pin) — \(path)"
    }

    /// The variables to hand a child process explicitly, so a call site that builds a child
    /// environment from scratch cannot drop the Xcode.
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
    /// > Important: A leading `~` is not expanded. `armador xcode-pin` writes an absolute path, so a
    /// > `~` was set by hand, and the error names that literal value rather than a guess.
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

    /// The Xcode this run is pinned to; there is no fallback.
    ///
    /// - Parameters:
    ///   - environment: the process environment, which under `mise run` / `mise exec` carries
    ///     `DEVELOPER_DIR` and `XCODE_VERSION`.
    ///   - fileExists: probe for a path, injected so tests can describe any machine.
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
