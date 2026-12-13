//
//  TestRunContext.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  What a run's record carries that the run's figures do not: which session it belongs to
//  (``TestSession``), when it started and ended (UTC), the `-testPlan` it passed, and the GitHub Actions
//  run it ran in. `armador test` builds one per run; the Markdown summary renders none of it, which is
//  why every field has a neutral default and a summary built without one renders unchanged.
//

import Foundation

public struct TestRunContext: Sendable, Equatable {
    public let sessionID: String
    public let startedAt: Date
    public let endedAt: Date
    public let testPlan: String?
    public let ci: TestRunRecord.CIRun?
    /// Whether the run was a build-for-testing run, which executes no test (``TestBuildMode/runsTests``).
    public let buildOnly: Bool

    public init(sessionID: String = "",
                startedAt: Date = Date(timeIntervalSince1970: 0),
                endedAt: Date = Date(timeIntervalSince1970: 0),
                testPlan: String? = nil,
                ci: TestRunRecord.CIRun? = nil,
                buildOnly: Bool = false) {
        self.sessionID = sessionID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.testPlan = testPlan
        self.ci = ci
        self.buildOnly = buildOnly
    }
}
