//
//  TestRunRecordStore.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Reads every run record (``TestRunRecord``) in `build/` for the test report.
///
/// A file that does not decode, or carries another `schemaVersion`, is returned by name so the caller
/// can say so, never guessed at. Plain `FileManager` and `Data`, so it builds on Linux.
public struct TestRunRecordStore: Sendable {
    /// What a read of `build/` found.
    public struct Contents: Sendable, Equatable {
        /// The readable records, by file name.
        public let records: [TestRunRecord]
        /// The file names that looked like records but could not be read.
        public let unreadable: [String]
    }

    public let buildDir: URL

    public init(buildDir: URL) {
        self.buildDir = buildDir
    }

    /// Whether a file name is a run record's: `TestRun.json` or `TestRun-<label>.json`.
    public static func isRecordFileName(_ name: String) -> Bool {
        name == "TestRun.json" || (name.hasPrefix("TestRun-") && name.hasSuffix(".json"))
    }

    /// Every record in `build/`; an absent directory reads as none.
    public func read() -> Contents {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: buildDir.path)) ?? []
        var records: [TestRunRecord] = []
        var unreadable: [String] = []
        for name in names.filter(Self.isRecordFileName).sorted() {
            let url = buildDir.appendingPathComponent(name)
            guard let data = try? Data(contentsOf: url),
                  let record = try? ArmadorJSON.decoder().decode(TestRunRecord.self, from: data),
                  record.schemaVersion == TestRunRecord.currentSchemaVersion else {
                unreadable.append(name)
                continue
            }
            records.append(record)
        }
        return Contents(records: records, unreadable: unreadable)
    }
}
