//
//  CodeStyleHeaders+Files.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CodeStyleHeaders {
    /// Every `.swift` file under `paths`, deduplicated and sorted by path. A file argument counts
    /// unless excluded; a missing path throws.
    public static func swiftFiles(in paths: [String],
                                  root: URL,
                                  fileManager: FileManager = .default) throws(CodeStyleHeaderError) -> [URL] {
        var files: [URL] = []
        for path in paths {
            let url = (path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path))
                .standardizedFileURL
            var isDirectory: ObjCBool = false
            guard fileManager.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
                throw .missingPath(path)
            }
            if isDirectory.boolValue {
                files += swiftFiles(under: url, root: root, fileManager: fileManager)
            } else if shouldFormat(url, root: root) {
                files.append(url)
            }
        }
        return Array(Set(files)).sorted { $0.path < $1.path }
    }

    /// The `.swift` files under `directory`, skipping hidden entries and excluded directories.
    static func swiftFiles(under directory: URL, root: URL, fileManager: FileManager) -> [URL] {
        guard let enumerator = fileManager.enumerator(at: directory,
                                                      includingPropertiesForKeys: [.isDirectoryKey],
                                                      options: [.skipsHiddenFiles]) else {
            return []
        }
        var files: [URL] = []
        for case let url as URL in enumerator {
            if isExcluded(url, root: root) {
                enumerator.skipDescendants()
                continue
            }
            if shouldFormat(url, root: root) {
                files.append(url.standardizedFileURL)
            }
        }
        return files
    }

    static func shouldFormat(_ url: URL, root: URL) -> Bool {
        url.pathExtension == "swift" && !isExcluded(url, root: root)
    }

    /// Whether the path runs through a `.build`, `Derived` or `tmp` directory below `root`. The part of
    /// the path above `root` does not count: a checkout that itself sits under a `tmp` directory is
    /// still checked.
    static func isExcluded(_ url: URL, root: URL) -> Bool {
        let components = relativePath(url, root: root).split(separator: "/").map(String.init)
        return components.contains(".build") || components.contains("Derived") || components.contains("tmp")
    }

    /// `url`'s path relative to `root`, or the absolute path when it lies outside.
    static func relativePath(_ url: URL, root: URL) -> String {
        let rootPath = root.standardizedFileURL.path
        let path = url.standardizedFileURL.path
        guard path.hasPrefix(rootPath + "/") else {
            return path
        }
        return String(path.dropFirst(rootPath.count + 1))
    }
}
