//
//  DocsTasksTests+MergedArchive.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension DocsTasksTests {
    @Suite("the merged archive's place")
    struct MergedArchive {
        @Test("the merged archive's folder is created when the app has none")
        func folderCreated() throws {
            // Given: a root with no documentation/docc.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("docs-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)

            // When: the merged archive's place is prepared.
            try DocsLayout.prepareMergedArchive(root: root)

            // Then: the folder docc merge writes into exists, and holds no archive yet.
            let folder = root.appendingPathComponent("documentation/docc")
            #expect(DocsCatalogs.isDirectory(folder, fileManager: .default))
            #expect(!FileManager.default.fileExists(atPath: root.appendingPathComponent(DocsLayout.mergedArchive).path))
        }

        @Test("an old merged archive is deleted and its folder stays")
        func oldArchiveDeleted() throws {
            // Given: a root whose merged archive holds a file.
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("docs-\(UUID().uuidString)")
            defer { try? FileManager.default.removeItem(at: root) }
            let archive = root.appendingPathComponent(DocsLayout.mergedArchive)
            try FileManager.default.createDirectory(at: archive, withIntermediateDirectories: true)
            try Data().write(to: archive.appendingPathComponent("index.html"))

            // When: the merged archive's place is prepared.
            try DocsLayout.prepareMergedArchive(root: root)

            // Then: the old archive is gone and the folder around it remains.
            #expect(!FileManager.default.fileExists(atPath: archive.path))
            #expect(DocsCatalogs.isDirectory(archive.deletingLastPathComponent(), fileManager: .default))
        }
    }
}
