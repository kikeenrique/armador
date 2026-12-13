//
//  DependencyRow.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public struct DependencyRow: Equatable, Sendable {
    public let name: String
    public let current: String
    public let latest: String
    public let outdated: Bool? // nil = could not determine
    public let note: String

    public init(name: String, current: String, latest: String, outdated: Bool?, note: String = "") {
        self.name = name
        self.current = current
        self.latest = latest
        self.outdated = outdated
        self.note = note
    }
}
