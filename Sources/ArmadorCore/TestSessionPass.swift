//
//  TestSessionPass.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One pass verdict a mise task noted for its session (`armador test-session note-pass`) — the verdict
//  the task itself decided, which can differ from the pass's exit code: `test-uitests` rules a red
//  audit pass INCONCLUSIVE when the audit tool, not the app, failed. The label is the pass's
//  `armador test --label`, so a verdict lines up with that pass's record.
//

import Foundation

public struct TestSessionPass: Sendable, Equatable, Codable {
    /// The task's verdict on the pass.
    public enum Verdict: String, Sendable, Equatable, Codable, CaseIterable {
        case passed
        case failed
        /// Neither: the pass could not decide (a tool failure), so it does not gate.
        case inconclusive
    }

    public let label: String
    public let verdict: Verdict
    public let reason: String
    public let notedAt: Date

    public init(label: String, verdict: Verdict, reason: String, notedAt: Date) {
        self.label = label
        self.verdict = verdict
        self.reason = reason
        self.notedAt = notedAt
    }
}
