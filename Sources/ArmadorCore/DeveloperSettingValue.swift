//
//  DeveloperSettingValue.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// A resolved setting of the developer: its value, trimmed and never blank, and where it comes from.
public struct DeveloperSettingValue: Equatable, Sendable {
    public let value: String
    public let source: DeveloperSettingSource

    public init(value: String, source: DeveloperSettingSource) {
        self.value = value
        self.source = source
    }
}
