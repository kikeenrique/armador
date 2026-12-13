//
//  GeneratedFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One file armador writes into an app from its support files: the path below the app's root, the
/// exact contents, and whether it must be executable (a mise file task is).
public struct GeneratedFile: Equatable, Sendable {
    public let relativePath: String
    public let contents: String
    public let isExecutable: Bool

    public init(relativePath: String, contents: String, isExecutable: Bool) {
        self.relativePath = relativePath
        self.contents = contents
        self.isExecutable = isExecutable
    }
}
