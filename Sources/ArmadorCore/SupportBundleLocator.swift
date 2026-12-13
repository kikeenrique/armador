//
//  SupportBundleLocator.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Finds the support files beside the armador binary.
///
/// SwiftPM's own accessor traps when the bundle is absent; a command should instead fail with a
/// message naming the folder it expected, so the lookup is done here.
public enum SupportBundleLocator {
    /// The file every support bundle holds; its presence tells the resource folder from an empty one.
    public static let wowFileName = "wow.md"

    /// The folder holding `wow.md` and `tasks/`, for a bundle named `bundleName` beside `executable`.
    /// Symlinks are resolved first: an installer may link the binary from elsewhere (Homebrew links
    /// `bin/armador` into `libexec/`), and the bundle sits beside the real file, not beside the link.
    public static func resourceDirectory(bundleName: String,
                                         executable: URL,
                                         fileManager: FileManager = .default) throws(SupportBundleError) -> URL {
        try resourceDirectory(bundleName: bundleName,
                              executableDirectory: executable.resolvingSymlinksInPath().deletingLastPathComponent(),
                              fileManager: fileManager)
    }

    /// The folder holding `wow.md` and `tasks/`, for a bundle named `bundleName` beside the executable
    /// in `executableDirectory`. Apple platforms name it `.bundle` (flat, or with `Contents/Resources`
    /// when Xcode's build system made it), other platforms `.resources`.
    public static func resourceDirectory(bundleName: String,
                                         executableDirectory: URL,
                                         fileManager: FileManager = .default) throws(SupportBundleError) -> URL {
        let bundles = ["bundle", "resources"].map {
            executableDirectory.appendingPathComponent("\(bundleName).\($0)", isDirectory: true)
        }
        guard let bundle = bundles.first(where: { fileManager.fileExists(atPath: $0.path) }) else {
            throw .missing(expected: bundles.map(\.path))
        }
        let candidates = [bundle, bundle.appendingPathComponent("Contents/Resources", isDirectory: true)]
        guard let directory = candidates.first(where: {
            fileManager.fileExists(atPath: $0.appendingPathComponent(wowFileName).path)
        }) else {
            throw .incomplete(directory: bundle.path, missingFile: wowFileName)
        }
        return directory
    }
}
