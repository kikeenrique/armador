//
//  CodeStyleFixInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador code-style-fix`'s two children, in order: the module-aware header fix
//  (`scripts/code-style-headers.swift --fix`), then SwiftFormat against `.swift-format`. With no path
//  argument both run over the same default surface `code-style-check` verifies. `SDKROOT` is cleared
//  first, as the shell task's `unset SDKROOT` did: an SDK selected for a device build would make
//  `swift` compile the header script against it.
//

/// The argv of `code-style-fix`'s two steps.
public enum CodeStyleFixInvocation {
    /// The paths fixed when none is given — the same list `code-style-check` verifies.
    public static let defaultPaths = ["Projects", "Tuist", "Project.swift", "Tuist.swift", "scripts"]
    /// The header script, relative to the repo root.
    public static let headerScript = "scripts/code-style-headers.swift"
    /// The SwiftFormat configuration, relative to the repo root.
    public static let swiftFormatConfiguration = ".swift-format"
    /// The directories SwiftFormat never touches, as its `--exclude` list.
    public static let swiftFormatExclusions = "Tuist/.build,Derived,tmp"
    /// The variable cleared from armador's environment before either child starts.
    public static let clearedVariable = "SDKROOT"

    /// `paths`, or the defaults when it is empty.
    public static func paths(_ arguments: [String]) -> [String] {
        arguments.isEmpty ? defaultPaths : arguments
    }

    /// `swift`'s arguments for the header fix.
    public static func headerArguments(paths: [String]) -> [String] {
        [headerScript, "--fix"] + paths
    }

    /// `swiftformat`'s arguments.
    public static func swiftFormatArguments(paths: [String]) -> [String] {
        ["--config", swiftFormatConfiguration] + paths + ["--exclude", swiftFormatExclusions, "--cache", "ignore"]
    }
}
