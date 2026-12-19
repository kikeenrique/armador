//
//  CodeStyleHeaders+Defaults.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CodeStyleHeaders {
    /// The first-level folders that are never a nested package, though one may hold a `Package.swift`:
    /// armador's build folder, and the folders the header step skips (``isExcluded(_:root:)``).
    static let notNestedPackageFolders: Set<String> = ["build", ".build", "Derived", "tmp"]

    /// The folders at the first level of the repository at `root` that hold a `Package.swift`: Swift
    /// packages nested in an app's repository, beside its modules folder. The Tuist folder at
    /// `tuistFolder` holds Tuist's own dependency manifest and is not one; neither is a build or scratch
    /// folder. Sorted by name.
    public static func nestedPackages(root: URL,
                                      tuistFolder: String,
                                      fileManager: FileManager = .default) -> [String] {
        let entries = (try? fileManager.contentsOfDirectory(at: root,
                                                            includingPropertiesForKeys: [.isDirectoryKey],
                                                            options: [.skipsHiddenFiles])) ?? []
        let packages = entries.map(\.lastPathComponent).filter { name in
            let manifest = root.appendingPathComponent(name).appendingPathComponent(GatheredPackage.manifest)
            return name != tuistFolder && !notNestedPackageFolders.contains(name)
                && fileManager.fileExists(atPath: manifest.path)
        }
        return packages.sorted()
    }

    /// `defaults` without the paths that do not exist under `root`, each once in its order. A default
    /// names a folder an app may not have, such as `scripts`, so a missing one is left out silently;
    /// a path the caller names is never passed here and still fails when missing.
    public static func presentDefaultPaths(_ defaults: [String],
                                           root: URL,
                                           fileManager: FileManager = .default) -> [String] {
        var seen: Set<String> = []
        return defaults.filter { path in
            let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path)
            return fileManager.fileExists(atPath: url.path) && seen.insert(path).inserted
        }
    }
}
