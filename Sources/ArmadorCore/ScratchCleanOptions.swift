//
//  ScratchCleanOptions.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one `clean-scratch` run was asked to do.
///
/// Parsed by hand rather than by ArgumentParser so a usage error is one `clean-scratch:` line with
/// exit 2 (ArgumentParser's exits 64): the last scope flag wins and `--keep` takes the next argument
/// whatever it is. `--root` points the run at a fixture, but the root still passes every guard of
/// ``ScratchCleanPlan``.
public struct ScratchCleanOptions: Equatable, Sendable {
    /// The usage line every unknown argument names.
    static let usage = "use --build, --tmp, --all, --dry-run, --keep NAME"

    /// Which scratch directories to empty.
    public var scope: ScratchScope = .unspecified
    /// Print what would go and delete nothing.
    public var dryRun = false
    /// Entry names spared, in the order given.
    public var keep: [String] = []
    /// The project root, when given; `nil` means the environment's.
    public var root: String?

    public init(scope: ScratchScope = .unspecified, dryRun: Bool = false, keep: [String] = [], root: String? = nil) {
        self.scope = scope
        self.dryRun = dryRun
        self.keep = keep
        self.root = root
    }

    /// Parses `arguments`; throws ``ScratchCleanError/usage(_:)`` on anything it does not accept.
    public static func parse(_ arguments: [String]) throws(ScratchCleanError) -> ScratchCleanOptions {
        var options = ScratchCleanOptions()
        var pending: String?
        for argument in arguments {
            if let flag = pending {
                pending = nil
                if flag == "--keep" {
                    try options.keep.append(keepName(argument))
                } else {
                    options.root = argument
                }
                continue
            }
            switch argument {
            case "--build":
                options.scope = .build
            case "--tmp":
                options.scope = .tmp
            case "--all":
                options.scope = .all
            case "--dry-run":
                options.dryRun = true
            case "--keep",
                 "--root":
                pending = argument
            default:
                if argument.hasPrefix("--keep=") {
                    try options.keep.append(keepName(String(argument.dropFirst("--keep=".count))))
                } else if argument.hasPrefix("--root=") {
                    options.root = String(argument.dropFirst("--root=".count))
                } else {
                    throw .usage("unknown argument '\(argument)' (\(usage))")
                }
            }
        }
        if let flag = pending {
            throw .usage(flag == "--keep" ? "--keep needs a name" : "--root needs a path")
        }
        return options
    }

    /// `name` when it is a bare entry name.
    static func keepName(_ name: String) throws(ScratchCleanError) -> String {
        guard ScratchCleanPlan.isBareName(name) else {
            throw .usage("--keep takes a bare entry name")
        }
        return name
    }
}
