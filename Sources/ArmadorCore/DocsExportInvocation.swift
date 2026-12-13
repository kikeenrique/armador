//
//  DocsExportInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The `docs-export` transform of the merged archive into a static site, and its lines.
public enum DocsExportInvocation {
    /// The base path a site is hosted under when none is given.
    public static let defaultBasePath = "/"

    /// The lines after a successful export.
    public static var doneLines: [String] {
        [
            "Exported to: \(DocsLayout.site)",
            "Serve: python3 -m http.server 8000 --directory \(DocsLayout.site)"
        ]
    }

    /// The hosting base path `arguments` name: the first one, or ``defaultBasePath``.
    public static func basePath(_ arguments: [String]) -> String {
        guard let first = arguments.first, !first.isEmpty else {
            return defaultBasePath
        }
        return first
    }

    /// `xcrun`'s arguments to export the merged archive under `basePath`.
    public static func transformArguments(basePath: String) -> [String] {
        [
            "docc", "process-archive", "transform-for-static-hosting",
            DocsLayout.mergedArchive,
            "--output-path", DocsLayout.site,
            "--hosting-base-path", basePath
        ]
    }
}
