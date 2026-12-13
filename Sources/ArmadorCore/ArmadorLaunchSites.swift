//
//  ArmadorLaunchSites.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What the launch sites of one armador file run.
public struct ArmadorLaunchSites: Equatable, Sendable {
    /// The programs the file's resolved launch sites run (dispatchers already resolved to their tool).
    public var tools: Set<String> = []
    /// The expressions of the launch sites whose program the scanner could not read, in source order.
    public var unresolved: [String] = []

    /// Sites as found.
    public init(tools: Set<String> = [], unresolved: [String] = []) {
        self.tools = tools
        self.unresolved = unresolved
    }
}
