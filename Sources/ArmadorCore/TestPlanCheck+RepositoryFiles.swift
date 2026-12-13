//
//  TestPlanCheck+RepositoryFiles.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension TestPlanCheck {
    /// The flag a scheme or manifest would hold a test back with. Assembled rather than written as one
    /// literal, because armador's own guard test refuses any source that spells it as a string literal.
    private static let skipTestingFlag = "-" + "skip-testing:"

    /// The parts file, when there is one, decodes and breaks none of ``TestPartsFile/problems``; a
    /// repository without one has nothing to check.
    ///
    /// `path` names the file in each problem: ``partsFileName`` for `check-test-plans`, and the `--file`
    /// given for `armador test-parts`, which runs this same check on whichever file it is about to use.
    static func partsFileProblems(_ text: String?, path: String = partsFileName) -> [String] {
        guard let text else {
            return []
        }
        do {
            return try TestPartsFile.decode(Data(text.utf8), path: path).problems.map { "\(path): \($0)" }
        } catch {
            return [error.message]
        }
    }

    /// No Tuist manifest generates a `skippedTests` list into a scheme's test action, or builds the
    /// skip-testing flag: either holds a suite back with no command line saying so, a skip list one
    /// layer below armador (ADR-0009). Only code and string literals count: a comment that names either
    /// spelling holds nothing back.
    static func manifestProblems(_ files: [String: String]) -> [String] {
        files.keys.sorted().flatMap { path in
            let words = SwiftTokenizer.tokens(in: files[path] ?? "").compactMap { token -> String? in
                switch token {
                case let .identifier(name):
                    name
                case let .string(text, _):
                    text
                case .punctuation:
                    nil
                }
            }
            let mentions = { (text: String) in words.contains { $0.contains(text) } }
            return (mentions("skippedTests") ? ["\(path) generates a skippedTests list into a scheme test action"] : [])
                + (mentions(skipTestingFlag) ? ["\(path) builds a \(skipTestingFlag) argument"] : [])
        }
    }
}
