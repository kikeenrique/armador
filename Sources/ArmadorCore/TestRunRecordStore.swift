//
//  TestRunRecordStore.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Reads the run records (``TestRunRecord``) in `build/`: every one for the test report, one label's for
/// `armador showcase`.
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

    private static func record(at url: URL) -> TestRunRecord? {
        guard let data = try? Data(contentsOf: url),
              let record = try? ArmadorJSON.decoder().decode(TestRunRecord.self, from: data),
              record.schemaVersion == TestRunRecord.currentSchemaVersion else {
            return nil
        }
        return record
    }

    /// Every record in `build/`; an absent directory reads as none.
    public func read() -> Contents {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: buildDir.path)) ?? []
        var records: [TestRunRecord] = []
        var unreadable: [String] = []
        for name in names.filter(Self.isRecordFileName).sorted() {
            guard let record = Self.record(at: buildDir.appendingPathComponent(name)) else {
                unreadable.append(name)
                continue
            }
            records.append(record)
        }
        return Contents(records: records, unreadable: unreadable)
    }

    /// The record of the last run under `label`; `nil` when there is none or it cannot be read.
    public func record(label: String) -> TestRunRecord? {
        Self.record(at: TestRunRecord.fileURL(label: label, buildDir: buildDir))
    }
}
