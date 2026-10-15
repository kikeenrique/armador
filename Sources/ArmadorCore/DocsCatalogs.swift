//
//  DocsCatalogs.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The modules the DocC tasks know are the ones with a catalog: every directory named `*.docc` at
//  most three levels below `Projects/` (`Projects/<Module>/Sources/<Module>.docc`), as the shell
//  task's `find Projects -maxdepth 3 -name "*.docc" -type d` found them — hidden directories
//  included, a symbolic link never followed nor matched. A module without a catalog is not checked
//  at all. Paths and names are listed in `sort`'s order here: case folded, then bytes.
//

import Foundation

/// Finding the DocC catalogs.
public enum DocsCatalogs {
    /// How many levels below `Projects/` a catalog may sit.
    public static let maximumDepth = 3

    /// The catalogs under `root`'s `Projects/`, as paths relative to `root`
    /// (`Projects/<Module>/Sources/<Module>.docc`), sorted.
    public static func catalogPaths(root: URL, fileManager: FileManager = .default) -> [String] {
        var found: [String] = []
        collect(DocsLayout.projectsDirectory, root: root, depth: 1, fileManager: fileManager, into: &found)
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
