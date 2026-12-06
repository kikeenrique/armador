//
//  TestPlanCheck+RepositoryFiles.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public extension TestPlanCheck {
    /// The flag a scheme or manifest would hold a test back with. Assembled rather than written as one
    /// literal, because armador's own guard test refuses any source that spells it as a string literal.
    private static let skipTestingFlag = "-" + "skip-testing:"

    /// The parts file, when there is one, decodes and breaks none of ``TestPartsFile/problems``; a
    /// repository without one has nothing to check.
    static func partsFileProblems(_ text: String?) -> [String] {
        guard let text else {
            return []
        }
        do {
            return try TestPartsFile.decode(Data(text.utf8), path: partsFileName).problems.map { "\(partsFileName): \($0)" }
        } catch {
            return [error.message]
        }
    }

    /// No Tuist manifest generates a `skippedTests` list into a scheme's test action, or builds the
    /// skip-testing flag: either holds a suite back with no command line saying so, a skip list one
    /// layer below armador (ADR-0072).
    static func manifestProblems(_ files: [String: String]) -> [String] {
        files.keys.sorted().flatMap { path in
            let text = files[path] ?? ""
            return (text.contains("skippedTests") ? ["\(path) generates a skippedTests list into a scheme test action"] : [])
                + (text.contains(skipTestingFlag) ? ["\(path) builds a \(skipTestingFlag) argument"] : [])
        }
    }
}
