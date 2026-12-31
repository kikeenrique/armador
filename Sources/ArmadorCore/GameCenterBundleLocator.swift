//
//  GameCenterBundleLocator.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Finds the app's `.gamekit` bundle when no path is given: a walk of the repository, because no gathered
/// fact lists an app's resources.
public enum GameCenterBundleLocator {
    /// The folders the walk never enters, beside the hidden ones: build output, generated projects,
    /// fetched dependencies and scratch, where a copy of the bundle is not the app's source.
    static let skippedFolders: Set<String> = [
        "build", "Build", "Derived", "DerivedData", "Pods", "Carthage", "SourcePackages", "node_modules", "tmp"
    ]

    /// Every `.gamekit` folder under `root`, repository-relative and sorted. Symbolic links are not
    /// followed.
    public static func bundles(under root: URL, fileManager: FileManager = .default) -> [String] {
        var found: [String] = []
        var folders = [""]
        while let folder = folders.popLast() {
            let url = folder.isEmpty ? root : root.appendingPathComponent(folder)
            let names = (try? fileManager.contentsOfDirectory(atPath: url.path)) ?? []
            for name in names where !name.hasPrefix(".") && !skippedFolders.contains(name) {
                let type = try? fileManager.attributesOfItem(atPath: url.appendingPathComponent(name).path)[.type]
                guard type as? FileAttributeType == .typeDirectory else {
                    continue
                }
                let path = folder.isEmpty ? name : "\(folder)/\(name)"
                if (name as NSString).pathExtension == GameCenterBundle.folderExtension {
                    found.append(path)
                } else {
                    folders.append(path)
                }
            }
        }
        return found.sorted()
    }

    /// The one bundle among those found; throws a ``GameCenterBundleLocatorError`` for none or several.
    public static func single(_ found: [String]) throws -> String {
        guard found.count == 1 else {
            throw GameCenterBundleLocatorError(found: found)
        }
        return found[0]
    }
}
