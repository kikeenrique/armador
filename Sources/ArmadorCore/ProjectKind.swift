//
//  ProjectKind.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What a repository armador works on is: an app built with Tuist, or a plain Swift package. A
/// located Tuist manifest makes it an app; otherwise a `Package.swift` at the root makes it a package.
/// Tuist's own `Package.swift` sits in `Tuist/`, never at the root, so it decides nothing.
public enum ProjectKind: String, Codable, Equatable, Sendable {
    /// An app whose `Workspace.swift` or `Project.swift` ``TuistFolder`` locates.
    case tuistApp = "tuist-app"
    /// A repository with a `Package.swift` at its root and no Tuist manifest.
    case swiftPackage = "swift-package"

    /// The kind of a repository from what is on disk: the Tuist manifest wins when both exist; nil
    /// when there is neither.
    public static func decide(tuistManifestFound: Bool, rootPackageManifest: Bool) -> ProjectKind? {
        if tuistManifestFound {
            return .tuistApp
        }
        return rootPackageManifest ? .swiftPackage : nil
    }

    /// The kind of the repository at `root`: ``TuistFolder/locate(root:fileManager:)`` finding one folder
    /// or several counts as Tuist manifests found.
    public static func detect(root: URL, fileManager: FileManager = .default) -> ProjectKind? {
        let tuistFound: Bool
        do {
            _ = try TuistFolder.locate(root: root, fileManager: fileManager)
            tuistFound = true
        } catch {
            tuistFound = error != .none
        }
        let package = fileManager.fileExists(atPath: root.appendingPathComponent("Package.swift").path)
        return decide(tuistManifestFound: tuistFound, rootPackageManifest: package)
    }
}
