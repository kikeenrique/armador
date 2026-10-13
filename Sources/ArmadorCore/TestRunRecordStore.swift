//
//  TestRunRecordStore.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Reads every run record in `build/` — `TestRun.json` and `TestRun-<label>.json` (``TestRunRecord``) —
//  for the test report. A file that cannot be decoded, or whose `schemaVersion` is not the one this
//  armador writes, is not a record it can read: it is returned by name so the caller can say so, never
//  guessed at. Plain `FileManager` and `Data` calls, so it builds on Linux like the rest of armador.
//

import Foundation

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
