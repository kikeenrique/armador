//
//  CodeStyleHeaders+Defaults.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CodeStyleHeaders {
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
