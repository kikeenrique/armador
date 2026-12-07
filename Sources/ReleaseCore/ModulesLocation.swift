//
//  ModulesLocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Where the modules sit in the app's repository: the folder `MODULES_DIR` names, relative to the
/// repository root, else `Projects`. Each module lives at `<folder>/<Module>/` with its `Sources/`,
/// `Tests/`, `SnapshotTests/` and other kind folders.
///
/// Every path armador builds or matches under the modules folder goes through this type, so an app that
/// keeps its modules elsewhere (`Sources/Modules`) sets one variable.
public enum ModulesLocation {
    /// The variable that names the folder holding the modules.
    public static let directoryVariable = "MODULES_DIR"

    /// The modules folder used when `MODULES_DIR` is unset or blank.
    public static let defaultDirectory = "Projects"

    /// The modules folder in this process, relative to the repository root.
    public static let directory = directory(environment: ProcessInfo.processInfo.environment)

    /// The modules folder `MODULES_DIR` names in `environment`, normalised (no empty or `.` component,
    /// no leading or trailing `/`); `Projects` when unset, blank or `.`.
    public static func directory(environment: [String: String]) -> String {
        let value = environment[directoryVariable]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let normalised = value
            .split(separator: "/", omittingEmptySubsequences: true)
            .filter { $0 != "." }
            .joined(separator: "/")
        return normalised.isEmpty ? defaultDirectory : normalised
    }

    /// The path components of `modulesDirectory`, for comparing against a split path.
    public static func components(of modulesDirectory: String = directory) -> [String] {
        modulesDirectory.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    }

    /// The components of the repository-relative `path` after the modules folder
    /// (`<Module>`, `<kind>`, …); nil when `path` is not under it. The folder itself gives an empty list.
    public static func moduleRelativeComponents(_ path: String,
                                                modulesDirectory: String = directory) -> [String]? {
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        return moduleRelativeComponents(parts: parts, modulesDirectory: modulesDirectory)
    }

    /// The components of an already split repository-relative path after the modules folder; nil when
    /// the path is not under it.
    public static func moduleRelativeComponents(parts: [String],
                                                modulesDirectory: String = directory) -> [String]? {
        let prefix = components(of: modulesDirectory)
        guard !prefix.isEmpty, parts.count >= prefix.count, Array(parts.prefix(prefix.count)) == prefix else {
            return nil
        }
        return Array(parts.dropFirst(prefix.count))
    }
}
