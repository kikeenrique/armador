//
//  SwiftPackageGuard.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The one check that stops a command a Swift package cannot serve: anything that needs a scheme, a
/// simulator, an archive or Tuist. The executable runs it before any command (``stopLine(command:kind:)``),
/// so no command carries a message of its own.
public enum SwiftPackageGuard {
    /// The commands that work on a Swift package: those the package's facts serve (`generate`, the
    /// header and format commands, `measures`, `machine`, the support files, the documents, `config`,
    /// `crashes` with `--process` or `--bundle-id`), and the ones that read no project at all (the
    /// toolchain, scratch, the command graph, the outdated report, the SwiftLint configuration).
    public static let commands: Set<String> = [
        "generate", "code-style-headers", "code-style-fix", "measures", "machine", "support-write",
        "support-check", "markdown-check", "roadmap", "config", "crashes", "clean-scratch", "commands-graph",
        "deps-outdated", "swiftlint-config-check", "xcode-locate", "xcode-pin", "help"
    ]

    /// The line a command stops with in a Swift package; nil when it runs: in a Tuist app, in a
    /// repository of no known kind (the command's own checks then speak), or for one of ``commands``.
    public static func stopLine(command: String, kind: ProjectKind?) -> String? {
        guard kind == .swiftPackage, !commands.contains(command) else {
            return nil
        }
        return line(command: command)
    }

    /// The line `machine` prints in place of the checks that need an app: the Xcode and simulator
    /// runtime pins, the Tuist floor and `BUILD_ENV`, which only `tuist` and `xcodebuild` read.
    public static let machineSkippedLine = """
    – Xcode, simulator runtime, Tuist and BUILD_ENV checks skipped: this repository is a Swift package.
    """

    /// The line itself: what the command needs, and that this repository is a Swift package.
    public static func line(command: String) -> String {
        "✗ \(command) needs an app built with Tuist (a scheme, a simulator, an archive or Tuist itself); "
            + "this repository is a Swift package."
    }
}
