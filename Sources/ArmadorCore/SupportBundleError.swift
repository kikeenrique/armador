//
//  SupportBundleError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Why armador's support files could not be read.
public enum SupportBundleError: Error, Equatable, CustomStringConvertible {
    /// No bundle at any of the places armador looks; `expected` lists them.
    case missing(expected: [String])
    /// The bundle is there but a file every bundle holds is not.
    case incomplete(directory: String, missingFile: String)

    public var description: String {
        switch self {
        case let .missing(expected):
            """
            armador's support files are missing. They ship beside the armador binary, in one of:
            \(expected.map { "  \($0)" }.joined(separator: "\n"))
            Install armador again (`mise install`); a binary copied without that folder cannot write \
            or check the shared way of working and the shared tasks.
            """
        case let .incomplete(directory, missingFile):
            "armador's support files at \(directory) are incomplete: \(missingFile) is missing. Install armador again."
        }
    }
}
