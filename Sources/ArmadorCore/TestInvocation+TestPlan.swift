//
//  TestInvocation+TestPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `-testPlan` a caller forwarded to xcodebuild, read back for the run's record and for the one
//  decision it drives: a plan owns the run's tuning (``TestInvocation/planOwnsTuning``). armador adds
//  no plan of its own and reads nothing inside the plan file; it only notices the one it was given.
//

import Foundation

extension TestInvocation {
    /// The value after the last `-testPlan` in the forwarded arguments, or `nil` when none was passed.
    public var testPlan: String? {
        Self.testPlan(in: extraArguments)
    }

    /// The value after the last `-testPlan` in `arguments`, or `nil` when none was passed — the same
    /// reading as ``testPlan``, for a caller that must decide before the invocation exists.
    public static func testPlan(in arguments: [String]) -> String? {
        guard let index = arguments.lastIndex(of: "-testPlan"), index + 1 < arguments.count else {
            return nil
        }
        return arguments[index + 1]
    }
}
