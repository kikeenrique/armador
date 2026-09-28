//
//  TestReportFixtures.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation

/// Run records for the test report's tests, built as the JSON document `armador test` writes and
/// decoded through ``ArmadorJSON`` — so a fixture is exactly a record a real run could leave in `build/`.
enum TestReportFixtures {
    static let start = Date(timeIntervalSince1970: 1_790_000_000)

    /// One failure `count` times over: `Mod.Suite testN`, a message, `Projects/Mod/Tests/Suite.swift:<10+N>`.
    static func failures(_ count: Int,
                         message: String = "XCTAssertEqual failed: (\"1\") is not equal to (\"2\")") -> [[String: Any]] {
        (0 ..< count).map { index in
            [
                "test": "Mod.Suite test\(index)",
                "message": message,
                "moreMessages": 0,
                "file": "Projects/Mod/Tests/Suite.swift",
                "line": 10 + index,
                "seconds": 0.25,
                "attempts": 2
            ]
        }
    }

    static func record(label: String,
                       session: String = "session-1",
                       status: String = "success",
                       passed: Int = 12,
                       failures: [[String: Any]] = [],
                       confirmedFlaky: [String] = [],
                       offset: TimeInterval = 0,
                       wall: Double = 83,
                       testSeconds: Double? = 34,
                       ci: [String: String] = [:]) throws -> TestRunRecord {
        var document: [String: Any] = [
            "schemaVersion": 1,
            "label": label,
            "platform": "macos",
            "scheme": "ExampleApp-Tests",
            "testPlan": "Logic",
            "startedAt": iso(start.addingTimeInterval(offset)),
            "endedAt": iso(start.addingTimeInterval(offset + wall)),
            "wallSeconds": wall,
            "status": status,
            "result": status == "success" ? "passed" : "failed",
            "resultsSource": "bundle",
            "counts": ["passed": passed, "failed": failures.count, "skipped": 1, "expectedFailures": 0, "other": 0],
            "failures": failures,
            "expectedFailures": [] as [Any],
            "buildErrors": [] as [Any],
            "flaky": [
                "confirmed": confirmedFlaky,
                "unconfirmed": [] as [String],
                "notFlaky": [] as [String],
                "checkedAgainstBundle": true
            ],
            "slowest": [["name": "Mod.Suite testSlow", "seconds": 12.34], ["name": "Mod.Suite testQuick", "seconds": 0.02]],
            "slowThresholdSeconds": 1.0,
            "slowTests": [] as [Any],
            "slowTestCount": 0,
            "defaultAllowanceSeconds": 120.0,
            "nearAllowanceChecked": true,
            "nearAllowance": [] as [Any],
            "xcresultPath": "build/TestResults-\(label).xcresult",
            "rawLogPath": "build/xcodebuild-\(label).log",
            "sessionID": session
        ]
        if let testSeconds {
            document["testSeconds"] = testSeconds
            document["testTimeSource"] = "xcresult"
            document["outsideSeconds"] = wall - testSeconds
        }
        if !ci.isEmpty {
            document["ci"] = ci
        }
        let data = try JSONSerialization.data(withJSONObject: document)
        return try ArmadorJSON.decoder().decode(TestRunRecord.self, from: data)
    }

    static func pass(_ label: String, _ verdict: TestSessionPass.Verdict, _ reason: String) -> TestSessionPass {
        TestSessionPass(label: label, verdict: verdict, reason: reason, notedAt: start)
    }

    static func iso(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.timeZone = TimeZone(identifier: "UTC")
        return formatter.string(from: date)
    }
}
