//
//  PlatformCommand.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The commands that take a platform as their argument, each with the platforms it takes.
///
/// The one definition behind a command's help and shell completion; a test holds the table of
/// `documentation/reference/commands.md` § The platforms each command takes to it. The app narrows it
/// further: a scheme that does not build for a platform refuses it too.
public enum PlatformCommand: String, CaseIterable, Sendable {
    case build
    case test
    case simEnsure = "sim-ensure"
    case simErase = "sim-erase"
    case simReset = "sim-reset"
    case simPrep = "sim-prep"
    case run
    case shot
    case crashes
    case simLogs = "sim-logs"
    case archive
    case export
    case validate
    case upload
    case status

    /// The platforms the command takes, in ``Platform``'s order.
    public var platforms: [Platform] {
        Platform.allCases.filter(takes)
    }

    /// Whether the command takes `platform`. `sim-ensure` takes macOS and has nothing to do for it, so a
    /// task can call it for every platform.
    public func takes(_ platform: Platform) -> Bool {
        switch self {
        case .build,
             .test,
             .simEnsure:
            true
        case .simErase,
             .simReset:
            platform != .macOS
        case .simPrep:
            platform.supports(.simPrep)
        case .run:
            platform.supports(.run)
        case .shot:
            platform.supports(.shot)
        case .crashes:
            platform.supports(.crashes)
        case .simLogs:
            platform.supports(.simLogs)
        case .archive,
             .export,
             .validate,
             .upload,
             .status:
            platform.isReleasable
        }
    }

    /// The help of the command's platform argument: `purpose`, the platforms it takes, then `note`.
    public func argumentHelp(_ purpose: String, note: String? = nil) -> String {
        let list = platforms.map(\.rawValue).joined(separator: " | ")
        return "\(purpose): \(list)." + (note.map { " \($0)" } ?? "")
    }

    /// The platform typed as `name`. One the command does not take is returned all the same: the command
    /// refuses it with its reason (``PlatformSupportError``), which a parse failure would lose.
    ///
    /// - Throws: ``PlatformArgumentError`` when `name` is no platform.
    public func platform(named name: String) throws(PlatformArgumentError) -> Platform {
        guard let platform = Platform(rawValue: name) else {
            throw PlatformArgumentError(command: self)
        }
        return platform
    }
}
