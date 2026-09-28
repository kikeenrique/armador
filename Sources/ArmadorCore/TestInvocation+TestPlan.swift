//
//  TestInvocation+TestPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `-testPlan` a caller forwarded to xcodebuild, read back for the run's record. armador adds no
//  plan of its own; it only reports the one it was given.
//

import Foundation

extension TestInvocation {
    /// The value after the last `-testPlan` in the forwarded arguments, or `nil` when none was passed.
    public var testPlan: String? {
        guard let index = extraArguments.lastIndex(of: "-testPlan"), index + 1 < extraArguments.count else {
            return nil
        }
        return extraArguments[index + 1]
    }
}
