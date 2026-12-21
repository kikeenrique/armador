//
//  NestedPackages.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The Swift packages nested in an app's repository, beside its modules folder: the header step reads
/// their files, and `docs --check` judges their catalogs. An app's gathered facts hold none of them, so
/// they are found on disk.
public enum NestedPackages {
    /// The first-level folders that are never a nested package, though one may hold a `Package.swift`:
    /// armador's build folder, and the folders the header step skips.
    static let excludedFolders: Set<String> = ["build", ".build", "Derived", "tmp"]

    /// The folders at the first level of the repository at `root` that hold a `Package.swift`. The
    /// Tuist folder at `tuistFolder` holds Tuist's own dependency manifest and is not one; neither is a
    /// build or scratch folder. Sorted by name.
    public static func folders(root: URL,
                               tuistFolder: String,
                               fileManager: FileManager = .default) -> [String] {
        let entries = (try? fileManager.contentsOfDirectory(at: root,
                                                            includingPropertiesForKeys: [.isDirectoryKey],
                                                            options: [.skipsHiddenFiles])) ?? []
        let packages = entries.map(\.lastPathComponent).filter { name in
            let manifest = root.appendingPathComponent(name).appendingPathComponent(GatheredPackage.manifest)
            return name != tuistFolder && !excludedFolders.contains(name)
                && fileManager.fileExists(atPath: manifest.path)
        }
        return packages.sorted()
    }
}
