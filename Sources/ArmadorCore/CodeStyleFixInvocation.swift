//
//  CodeStyleFixInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore

/// The paths and the SwiftFormat argv of `code-style-fix`, which runs SwiftFormat after the header
/// fix (``CodeStyleHeaders``).
public enum CodeStyleFixInvocation {
    /// The paths fixed when none is given — the same list `code-style-check` verifies.
    public static let defaultPaths = defaultPaths()

    /// The default paths, with the modules folder (`Projects` by default) first.
    public static func defaultPaths(modulesDirectory: String = ModulesLocation.directory) -> [String] {
        [modulesDirectory, "Tuist", "Project.swift", "Tuist.swift", "scripts"]
    }
    /// The SwiftFormat configuration, relative to the repo root.
    public static let swiftFormatConfiguration = ".swift-format"
    /// The directories SwiftFormat never touches, as its `--exclude` list.
    public static let swiftFormatExclusions = "Tuist/.build,Derived,tmp"

    /// `paths`, or the defaults when it is empty.
    public static func paths(_ arguments: [String]) -> [String] {
        arguments.isEmpty ? defaultPaths : arguments
    }

    /// `swiftformat`'s arguments.
    public static func swiftFormatArguments(paths: [String]) -> [String] {
        ["--config", swiftFormatConfiguration] + paths + ["--exclude", swiftFormatExclusions, "--cache", "ignore"]
    }
}
