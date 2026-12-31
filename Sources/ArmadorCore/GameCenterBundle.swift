//
//  GameCenterBundle.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The Game Center resources file Xcode's editor writes, a `.gamekit` folder, once it has been read and found
/// valid.
public struct GameCenterBundle: Equatable, Sendable {
    /// The folder's extension.
    public static let folderExtension = "gamekit"

    /// The document inside the folder; the pictures sit in folders beside it.
    public static let documentName = "gameCenterResources.json"

    /// The versions of the document armador reads (its `meta.version`).
    public static let knownVersions = ["2024-11-15"]

    /// The achievements, then the leaderboards, then the activities, each in the file's order.
    public let entries: [GameCenterEntry]
    /// What the file holds that is valid and not compared, one line each.
    public let notes: [String]

    public init(entries: [GameCenterEntry], notes: [String] = []) {
        self.entries = entries
        self.notes = notes
    }

    /// Reads and checks the bundle at `folder`; throws a ``GameCenterBundleError`` with every problem found.
    public static func read(folder: URL, fileManager: FileManager = .default) throws -> Self {
        guard let data = fileManager.contents(atPath: folder.appendingPathComponent(documentName).path) else {
            throw GameCenterBundleError(problems: ["\(documentName) is missing or cannot be read"])
        }
        return try GameCenterBundleParser.parse(data) { path in
            let file = folder.appendingPathComponent(path).path
            guard let attributes = try? fileManager.attributesOfItem(atPath: file),
                  attributes[.type] as? FileAttributeType == .typeRegular else {
                return nil
            }
            // Only the header and the length are used, so a large picture is not copied into memory.
            return try? Data(contentsOf: URL(fileURLWithPath: file), options: .mappedIfSafe)
        }
    }
}
