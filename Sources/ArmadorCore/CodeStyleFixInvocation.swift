//
//  CodeStyleFixInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador code-style-fix`'s two steps, in order: the module-aware header fix (``CodeStyleHeaders``
//  in `--fix` mode, run in process), then SwiftFormat against `.swift-format`. With no path argument
//  both run over the same default surface `code-style-check` verifies.
//

/// The paths and the SwiftFormat argv of `code-style-fix`.
public enum CodeStyleFixInvocation {
    /// The paths fixed when none is given — the same list `code-style-check` verifies.
    public static let defaultPaths = ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts"]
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
