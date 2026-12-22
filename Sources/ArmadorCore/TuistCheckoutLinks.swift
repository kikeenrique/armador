//
//  TuistCheckoutLinks.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The read-only check `armador generate` makes before any `tuist` step: whether an entry of the
/// `Tuist/` folder's `.build/checkouts` is a symbolic link whose target no longer exists.
///
/// Each entry links into the machine-wide package cache. When that cache is emptied the links dangle,
/// and `tuist install` fails on them instead of repairing them, so the fix is removing `Tuist/.build` by
/// hand (`reference/gotchas.md` § *An emptied user cache leaves `Tuist/.build/checkouts` pointing at
/// nothing*). This type only reports; it never deletes.
public enum TuistCheckoutLinks {
    /// The checkouts folder, relative to the `Tuist/` folder.
    public static let checkoutsPath = ".build/checkouts"

    /// The lines `generate` stops with when a checkout of the app at `root` links to nothing; empty when
    /// none does, or when there is no `Tuist/` folder or no checkouts folder yet. The `Tuist/` folder is
    /// the one serving the manifests in `tuistDirectory` (repository-relative).
    public static func stopLines(root: URL,
                                 tuistDirectory: String,
                                 fileManager: FileManager = .default) -> [String] {
        guard let tuist = TuistFolder.helpersFolder(root: root,
                                                    tuistDirectory: tuistDirectory,
                                                    fileManager: fileManager) else {
            return []
        }
        let checkouts = root.appendingPathComponent(tuist).appendingPathComponent(checkoutsPath)
        let dangling = danglingEntries(in: checkouts, fileManager: fileManager)
        return dangling.isEmpty ? [] : failureLines(dangling: dangling, tuistFolder: tuist)
    }

    /// The names of the entries of `directory` that are symbolic links to nothing, sorted; none when the
    /// folder is missing, as in a fresh checkout.
    public static func danglingEntries(in directory: URL, fileManager: FileManager = .default) -> [String] {
        let names = (try? fileManager.contentsOfDirectory(atPath: directory.path)) ?? []
        return names.filter { name in
            let path = directory.appendingPathComponent(name).path
            let attributes = try? fileManager.attributesOfItem(atPath: path)
            guard attributes?[.type] as? FileAttributeType == .typeSymbolicLink else {
                return false
            }
            // `fileExists` follows the link, so it is false exactly when the target is gone.
            return !fileManager.fileExists(atPath: path)
        }
        .sorted()
    }

    /// The error that stops the run: which entries, and the step only a person takes. `tuistFolder` is
    /// the repository-relative `Tuist/` folder.
    public static func failureLines(dangling: [String], tuistFolder: String) -> [String] {
        let one = dangling.count == 1
        return [
            "✗ generate: \(dangling.count) \(one ? "entry" : "entries") of \(tuistFolder)/\(checkoutsPath) "
                + "\(one ? "is a link" : "are links") to a package cache folder that no longer exists: "
                + dangling.joined(separator: ", "),
            "  `tuist install` cannot repair such a link, and armador deletes nothing. Remove \(tuistFolder)/.build "
                + "by hand, then run `mise run generate`, or `mise run generate --install --warm --generate` "
                + "in an app that uses Tuist's binary cache.",
            "  Why: armador's documentation/reference/gotchas.md § An emptied user cache leaves "
                + "`Tuist/.build/checkouts` pointing at nothing."
        ]
    }
}
