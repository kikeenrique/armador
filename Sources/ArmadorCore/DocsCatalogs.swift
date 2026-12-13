//
//  DocsCatalogs.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Finding the DocC catalogs: every `*.docc` directory at most three levels below the modules folder
/// (`Projects/` by default).
///
/// The modules the DocC tasks know are the ones with a catalog, so a module without one is never
/// checked. Hidden directories count; a symbolic link is neither followed nor matched.
public enum DocsCatalogs {
    /// How many levels below the modules folder a catalog may sit.
    public static let maximumDepth = 3

    /// The catalogs under `root`'s modules folder, as paths relative to `root`
    /// (`Projects/<Module>/Sources/<Module>.docc` by default), sorted.
    public static func catalogPaths(root: URL,
                                    modulesDirectory: String = DocsLayout.projectsDirectory,
                                    fileManager: FileManager = .default) -> [String] {
        var found: [String] = []
        collect(modulesDirectory, root: root, depth: 1, fileManager: fileManager, into: &found)
        return found.sorted(by: order)
    }

    /// The module each catalog documents — its directory name without `.docc` — sorted.
    public static func moduleNames(catalogPaths: [String]) -> [String] {
        catalogPaths.map(moduleName(catalogPath:)).sorted(by: order)
    }

    /// The module a catalog or an archive path names: its last component without the extension.
    public static func moduleName(catalogPath: String) -> String {
        let name = catalogPath.split(separator: "/").last.map(String.init) ?? catalogPath
        guard let dot = name.lastIndex(of: ".") else {
            return name
        }
        return String(name[..<dot])
    }

    /// `sort`'s order for these names and paths: case folded, then bytes (zsh's glob order too).
    public static func order(_ lhs: String, _ rhs: String) -> Bool {
        ScratchCleanPlan.globOrder(lhs, rhs)
    }

    /// Adds the catalogs in `relative` (a directory at `depth`) and below it, down to ``maximumDepth``.
    static func collect(_ relative: String, root: URL, depth: Int, fileManager: FileManager, into found: inout [String]) {
        let directory = root.appendingPathComponent(relative)
        guard depth <= maximumDepth, let names = try? fileManager.contentsOfDirectory(atPath: directory.path) else {
            return
        }
        for name in names {
            let path = relative + "/" + name
            guard isDirectory(root.appendingPathComponent(path), fileManager: fileManager) else {
                continue
            }
            if name.hasSuffix(".docc") {
                found.append(path)
            }
            collect(path, root: root, depth: depth + 1, fileManager: fileManager, into: &found)
        }
    }

    /// Whether `url` is a directory itself — a symbolic link to one is not.
    public static func isDirectory(_ url: URL, fileManager: FileManager) -> Bool {
        let attributes = try? fileManager.attributesOfItem(atPath: url.path)
        return attributes?[.type] as? FileAttributeType == .typeDirectory
    }
}
