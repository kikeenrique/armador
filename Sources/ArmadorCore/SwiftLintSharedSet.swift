//
//  SwiftLintSharedSet.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The shared lint set an app's file is compared with: the file armador ships, and what SwiftLint makes
/// of it alone.
public struct SwiftLintSharedSet: Sendable {
    /// The shared file as written.
    public let config: SwiftLintConfigFile
    /// The options SwiftLint applies with it.
    public let resolved: SwiftLintResolvedConfig
    /// The rules it runs, SwiftLint's defaults among them.
    public let enabledRules: Set<String>

    public init(config: SwiftLintConfigFile, resolved: SwiftLintResolvedConfig, enabledRules: Set<String>) {
        self.config = config
        self.resolved = resolved
        self.enabledRules = enabledRules
    }
}
