//
//  CodeStyleHeaders+Files.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
                files += swiftFiles(under: url, fileManager: fileManager)
            } else if shouldFormat(url) {
                files.append(url)
            }
        }
        return Array(Set(files)).sorted { $0.path < $1.path }
    }

    /// The `.swift` files under `directory`, skipping hidden entries and excluded directories.
    static func swiftFiles(under directory: URL, fileManager: FileManager) -> [URL] {
        guard let enumerator = fileManager.enumerator(at: directory,
                                                      includingPropertiesForKeys: [.isDirectoryKey],
                                                      options: [.skipsHiddenFiles]) else {
            return []
        }
        var files: [URL] = []
        for case let url as URL in enumerator {
            if isExcluded(url) {
                enumerator.skipDescendants()
                continue
            }
            if shouldFormat(url) {
                files.append(url.standardizedFileURL)
            }
        }
        return files
    }

    static func shouldFormat(_ url: URL) -> Bool {
        url.pathExtension == "swift" && !isExcluded(url)
    }

    /// Whether the path runs through a `.build`, `Derived` or `tmp` directory.
    static func isExcluded(_ url: URL) -> Bool {
        let components = url.standardizedFileURL.pathComponents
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
