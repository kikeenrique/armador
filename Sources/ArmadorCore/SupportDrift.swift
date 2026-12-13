//
//  SupportDrift.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One generated file in an app that is not what the pinned armador writes.
public struct SupportDrift: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case missing
        case differs
        case notExecutable
        /// An earlier armador wrote it and this one no longer ships it.
        case obsolete
    }

    public let relativePath: String
    public let kind: Kind

    public init(relativePath: String, kind: Kind) {
        self.relativePath = relativePath
        self.kind = kind
    }

    /// One line for the report.
    public var line: String {
        switch kind {
        case .missing:
            "\(relativePath) is missing"
        case .differs:
            "\(relativePath) differs from what this armador writes"
        case .notExecutable:
            "\(relativePath) is not executable"
        case .obsolete:
            "\(relativePath) is no longer shipped by this armador and should be removed"
        }
    }
}
