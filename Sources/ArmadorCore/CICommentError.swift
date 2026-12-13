//
//  CICommentError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why the PR comment (``CIComment``) could not be posted. `armador test-report --post` states it as a
/// `warning:` line and exits 0 — reporting never fails a job.
public enum CICommentError: Error, Sendable, Equatable, CustomStringConvertible {
    /// A runner variable the post needs is unset or empty.
    case missing(String)
    /// A `gh` call failed, or its output did not read: what was asked, and what came back.
    case github(String)

    public var description: String {
        switch self {
        case let .missing(name):
            "\(name) is not set"
        case let .github(message):
            message
        }
    }
}
