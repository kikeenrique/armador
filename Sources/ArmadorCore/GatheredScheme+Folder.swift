//
//  GatheredScheme+Folder.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension GatheredScheme {
    /// The folder under an `.xcodeproj` or `.xcworkspace` that holds its shared schemes.
    public static let schemesFolder = "xcshareddata/xcschemes"

    /// Tuist's own scheme that runs `tuist generate` from Xcode; it builds and tests nothing of the app.
    public static let tuistGenerateScheme = "Generate Project"

    /// The schemes under `container` (an `.xcodeproj` or `.xcworkspace`, absolute) whose folder is
    /// `containerDirectory` (repository-relative), sorted by name; empty when the folder is missing. A
    /// file that is not a scheme document is left out.
    public static func generated(in container: URL,
                                 containerDirectory: String,
                                 fileManager: FileManager = .default) -> [GatheredScheme] {
        let folder = container.appendingPathComponent(schemesFolder)
        let names = (try? fileManager.contentsOfDirectory(atPath: folder.path)) ?? []
        return names.sorted().compactMap { fileName -> GatheredScheme? in
            guard fileName.hasSuffix(".xcscheme") else {
                return nil
            }
            let name = String(fileName.dropLast(".xcscheme".count))
            guard name != tuistGenerateScheme,
                  let data = fileManager.contents(atPath: folder.appendingPathComponent(fileName).path),
                  let file = XcodeSchemeFile.parse(data) else {
                return nil
            }
            return GatheredScheme(name: name, file: file, containerDirectory: containerDirectory)
        }
    }
}
