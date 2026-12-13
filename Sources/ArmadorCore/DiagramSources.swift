//
//  DiagramSources.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Finding the diagram sources and their render targets — `armador diagrams`' file side. See
/// `specs/build-and-commands.md` § Style, docs, housekeeping.
public enum DiagramSources {
    /// The modules under `projectsDirectory` with `.mmd` files, by name; only `filter` when given.
    public static func modules(projectsDirectory: URL,
                               filter: String? = nil,
                               fileManager: FileManager = .default) -> [DiagramModule] {
        guard let directories = try? fileManager.contentsOfDirectory(at: projectsDirectory,
                                                                     includingPropertiesForKeys: nil,
                                                                     options: .skipsHiddenFiles) else {
            return []
        }
        var modules: [DiagramModule] = []
        for directory in directories.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let name = directory.lastPathComponent
            if let filter, filter != name {
                continue
            }
            guard let enumerator = fileManager.enumerator(at: directory.appendingPathComponent("Sources"),
                                                          includingPropertiesForKeys: nil) else {
                continue
            }
            let sources = enumerator.compactMap { $0 as? URL }
                .filter { $0.pathExtension == "mmd" }
                .sorted { $0.path < $1.path }
            if !sources.isEmpty {
                modules.append(DiagramModule(name: name, sources: sources))
            }
        }
        return modules
    }

    /// The nearest enclosing `Sources/` directory's `.docc` catalog's `Resources/`, or `nil` when
    /// that `Sources/` holds no catalog or there is no enclosing `Sources/`.
    public static func resourcesDirectory(for source: URL, fileManager: FileManager = .default) -> URL? {
        var current = source.deletingLastPathComponent()
        while current.path != "/", !current.path.isEmpty {
            if current.lastPathComponent == "Sources" {
                let contents = (try? fileManager.contentsOfDirectory(at: current, includingPropertiesForKeys: nil)) ?? []
                return contents.first { $0.pathExtension == "docc" }?.appendingPathComponent("Resources")
            }
            current = current.deletingLastPathComponent()
        }
        return nil
    }

    /// The PNG a source renders to inside `resources`: the source's name with `.png`.
    public static func pngFile(for source: URL, in resources: URL) -> URL {
        resources.appendingPathComponent(source.deletingPathExtension().lastPathComponent + ".png")
    }

    /// `mmdr`'s arguments to render `source` into `png`.
    public static func mmdrArguments(source: URL, png: URL) -> [String] {
        ["-i", source.path, "-o", png.path, "-e", "png"]
    }

    /// The line a run that finds no source prints: naming `filter`'s `Sources/` inside the modules folder
    /// when a module was asked for.
    public static func noSourcesMessage(filter: String?, modulesDirectory: String = ModulesLocation.directory) -> String {
        filter.map { "No .mmd files found in \(modulesDirectory)/\($0)/Sources/" } ?? "No .mmd files found in any module."
    }

    /// `--list`'s lines: one `  <Module>: <n> diagram(s)` per module, or the no-diagrams line.
    public static func listLines(_ modules: [DiagramModule]) -> [String] {
        guard !modules.isEmpty else {
            return ["No modules have .mmd diagram files."]
        }
        return modules.map { "  \($0.name): \($0.sources.count) diagram(s)" }
    }
}
