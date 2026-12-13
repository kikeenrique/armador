//
//  ModulesLocation.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where the modules sit in the app's repository, relative to the repository root: the common parent
/// of the module folders the gathered targets' sources sit in (``AppContext/modulesDirectory``), else
/// `Projects`. Each module lives at `<folder>/<Module>/` with its `Sources/`, `Tests/`, `SnapshotTests/`
/// and other kind folders.
///
/// Every path armador builds or matches under the modules folder goes through this type.
public enum ModulesLocation {
    /// The modules folder when the facts name none.
    public static let defaultDirectory = AppContext.placeholder.modulesDirectory

    /// The modules folder in this process, relative to the repository root.
    public static var directory: String {
        AppContextStore.current.modulesDirectory
    }

    /// The path components of `modulesDirectory`, for comparing against a split path.
    public static func components(of modulesDirectory: String = directory) -> [String] {
        modulesDirectory.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
    }

    /// The components of the repository-relative `path` after the modules folder
    /// (`<Module>`, `<kind>`, …); nil when `path` is not under it. The folder itself gives an empty list.
    public static func moduleRelativeComponents(_ path: String,
                                                modulesDirectory: String = directory) -> [String]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (not under the folder) is not empty (the folder)
        let parts = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        return moduleRelativeComponents(parts: parts, modulesDirectory: modulesDirectory)
    }

    /// The components of an already split repository-relative path after the modules folder; nil when
    /// the path is not under it.
    public static func moduleRelativeComponents(parts: [String],
                                                modulesDirectory: String = directory) -> [String]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (not under the folder) is not empty (the folder)
        let prefix = components(of: modulesDirectory)
        guard !prefix.isEmpty, parts.count >= prefix.count, Array(parts.prefix(prefix.count)) == prefix else {
            return nil
        }
        return Array(parts.dropFirst(prefix.count))
    }
}
